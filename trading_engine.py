# trading_engine.py
import asyncio
import pandas as pd
import numpy as np
from datetime import datetime, timedelta
from typing import Dict, List, Optional, Any, Tuple
import talib
import xgboost as xgb
from sklearn.preprocessing import StandardScaler
from sklearn.model_selection import train_test_split

from market_data import MarketAnalyzer, TechnicalAnalyzer
from broker_api import ZerodhaAPI
from risk_manager import RiskManager
from utils import logger, config_manager, is_market_open, get_nse_symbols
import time
import warnings
warnings.filterwarnings('ignore')


class BaseStrategy:
    """Base strategy class with common functionality"""

    def __init__(self, name: str):
        self.name = name
        self.signals: List[Dict[str, Any]] = []
        self.min_confidence = 0.6  # Minimum confidence to trade
        logger.info(f"Strategy '{name}' initialized")

    def analyze(self, symbol: str, data: pd.DataFrame, market_data: Dict) -> Dict[str, Any]:
        """Base analysis method - to be overridden by specific strategies"""
        return {
            'signal': 'HOLD',
            'confidence': 0.0,
            'entry_price': 0.0,
            'stop_loss': 0.0,
            'take_profit': 0.0,
            'reason': 'Base strategy - no action'
        }

    def validate_signal(self, signal: Dict[str, Any]) -> bool:
        """Validate if signal meets minimum requirements"""
        try:
            return (
                signal.get('confidence', 0) >= self.min_confidence and
                signal.get('signal') in ['BUY', 'SELL'] and
                signal.get('entry_price', 0) > 0 and
                signal.get('stop_loss', 0) > 0
            )
        except Exception:
            return False


class IntradayStrategy(BaseStrategy):
    """Intraday mean reversion and momentum strategy"""

    def __init__(self):
        super().__init__("Intraday Strategy")
        self.rsi_period = 14
        self.bb_period = 20
        self.volume_threshold = 1.5  # Volume should be 1.5x average

    def analyze(self, symbol: str, data: pd.DataFrame, market_data: Dict) -> Dict[str, Any]:
        """Intraday strategy analysis"""
        if data is None or len(data) < 50:
            return self._no_signal("Insufficient data")

        try:
            close_prices = data['Close'].values
            high_prices = data['High'].values
            low_prices = data['Low'].values
            volume = data['Volume'].values

            # RSI
            rsi = talib.RSI(close_prices, timeperiod=self.rsi_period)
            current_rsi = float(rsi[-1])

            # Bollinger Bands
            bb_upper, bb_middle, bb_lower = talib.BBANDS(close_prices, timeperiod=self.bb_period)

            # Moving averages
            ema_fast = talib.EMA(close_prices, timeperiod=9)
            ema_slow = talib.EMA(close_prices, timeperiod=21)

            # Volume analysis
            avg_volume = float(np.mean(volume[-20:])) if len(volume) >= 20 else float(np.mean(volume))
            current_volume = float(volume[-1])
            volume_ratio = current_volume / avg_volume if avg_volume > 0 else 0.0

            # Current values
            current_price = float(close_prices[-1])
            current_bb_upper = float(bb_upper[-1])
            current_bb_lower = float(bb_lower[-1])
            current_bb_middle = float(bb_middle[-1])
            current_ema_fast = float(ema_fast[-1])
            current_ema_slow = float(ema_slow[-1])

            # Signal generation
            signal_strength = 0.0
            reasons: List[str] = []

            # RSI signals
            if current_rsi < 30:  # Oversold
                signal_strength += 2.0
                reasons.append(f"RSI oversold ({current_rsi:.1f})")
            elif current_rsi > 70:  # Overbought
                signal_strength -= 2.0
                reasons.append(f"RSI overbought ({current_rsi:.1f})")

            # Bollinger Band signals
            if current_price <= current_bb_lower:
                signal_strength += 1.5
                reasons.append("Price at lower Bollinger Band")
            elif current_price >= current_bb_upper:
                signal_strength -= 1.5
                reasons.append("Price at upper Bollinger Band")

            # EMA crossover
            if len(ema_fast) >= 2 and len(ema_slow) >= 2:
                prev_ema_fast = float(ema_fast[-2])
                prev_ema_slow = float(ema_slow[-2])
                if current_ema_fast > current_ema_slow and prev_ema_fast <= prev_ema_slow:
                    signal_strength += 1.0
                    reasons.append("EMA bullish crossover")
                elif current_ema_fast < current_ema_slow and prev_ema_fast >= prev_ema_slow:
                    signal_strength -= 1.0
                    reasons.append("EMA bearish crossover")

            # Volume confirmation
            if volume_ratio >= self.volume_threshold:
                signal_strength *= 1.2
                reasons.append(f"High volume ({volume_ratio:.1f}x avg)")
            elif volume_ratio < 0.5:
                signal_strength *= 0.8
                reasons.append("Low volume")

            # Market sentiment adjustment
            market_sentiment = float(market_data.get('sentiment', {}).get('sentiment', 0))
            if market_sentiment > 0.2:
                signal_strength += 0.5
            elif market_sentiment < -0.2:
                signal_strength -= 0.5

            # Determine signal
            if signal_strength >= 2.5:
                signal = 'BUY'
                confidence = min(0.95, 0.6 + (signal_strength - 2.5) * 0.1)
                stop_loss = max(current_bb_lower, current_price * 0.98)
                take_profit = min(current_bb_upper, current_price * 1.04)
            elif signal_strength <= -2.5:
                signal = 'SELL'
                confidence = min(0.95, 0.6 + abs(signal_strength + 2.5) * 0.1)
                stop_loss = min(current_bb_upper, current_price * 1.02)
                take_profit = max(current_bb_lower, current_price * 0.96)
            else:
                return self._no_signal("No strong signal")

            return {
                'signal': signal,
                'confidence': float(confidence),
                'entry_price': float(current_price),
                'stop_loss': float(stop_loss),
                'take_profit': float(take_profit),
                'reason': '; '.join(reasons),
                'indicators': {
                    'rsi': current_rsi,
                    'bb_position': (current_price - current_bb_lower) / (current_bb_upper - current_bb_lower) if (current_bb_upper - current_bb_lower) != 0 else 0.0,
                    'ema_alignment': 'bullish' if current_ema_fast > current_ema_slow else 'bearish',
                    'volume_ratio': float(volume_ratio),
                    'signal_strength': float(signal_strength)
                }
            }

        except Exception as e:
            logger.error(f"Error in intraday strategy analysis: {e}")
            return self._no_signal(f"Analysis error: {e}")

    def _no_signal(self, reason: str) -> Dict[str, Any]:
        """Return no signal result"""
        return {
            'signal': 'HOLD',
            'confidence': 0.0,
            'entry_price': 0.0,
            'stop_loss': 0.0,
            'take_profit': 0.0,
            'reason': reason
        }


class ScalpingStrategy(BaseStrategy):
    """High-frequency scalping strategy"""

    def __init__(self):
        super().__init__("Scalping Strategy")
        self.min_spread = 0.1  # Minimum spread for scalping
        self.max_hold_minutes = 15  # Maximum hold time

    def analyze(self, symbol: str, data: pd.DataFrame, market_data: Dict) -> Dict[str, Any]:
        """Scalping strategy analysis"""
        if data is None or len(data) < 20:
            return self._no_signal("Insufficient data")

        try:
            close_prices = data['Close'].values
            high_prices = data['High'].values
            low_prices = data['Low'].values
            volume = data['Volume'].values

            # Very short-term indicators
            ema_5 = talib.EMA(close_prices, timeperiod=5)
            ema_10 = talib.EMA(close_prices, timeperiod=10)
            rsi_5 = talib.RSI(close_prices, timeperiod=5)

            # Price momentum
            momentum = talib.MOM(close_prices, timeperiod=3)

            # Volume analysis
            avg_volume = float(np.mean(volume[-10:])) if len(volume) >= 10 else float(np.mean(volume))
            current_volume = float(volume[-1])

            current_price = float(close_prices[-1])
            current_ema_5 = float(ema_5[-1])
            current_ema_10 = float(ema_10[-1])
            current_rsi = float(rsi_5[-1])
            current_momentum = float(momentum[-1])

            # Quick signal generation
            signal_points = 0.0
            reasons: List[str] = []

            # EMA crossover (very sensitive)
            if current_ema_5 > current_ema_10:
                if len(ema_5) >= 2 and len(ema_10) >= 2 and ema_5[-2] <= ema_10[-2]:
                    signal_points += 2.0
                    reasons.append("EMA 5/10 bullish crossover")
                else:
                    signal_points += 0.5
            else:
                if len(ema_5) >= 2 and len(ema_10) >= 2 and ema_5[-2] >= ema_10[-2]:
                    signal_points -= 2.0
                    reasons.append("EMA 5/10 bearish crossover")
                else:
                    signal_points -= 0.5

            # RSI extremes (for quick reversals)
            if current_rsi < 20:
                signal_points += 1.5
                reasons.append("RSI extremely oversold")
            elif current_rsi > 80:
                signal_points -= 1.5
                reasons.append("RSI extremely overbought")

            # Momentum
            if current_momentum > 0.5:
                signal_points += 1.0
                reasons.append("Positive momentum")
            elif current_momentum < -0.5:
                signal_points -= 1.0
                reasons.append("Negative momentum")

            # Volume confirmation
            if avg_volume > 0 and current_volume > avg_volume * 2:
                signal_points *= 1.3
                reasons.append("High volume spike")

            # Market hours check (scalping works best during high activity)
            current_hour = datetime.now().hour
            if 9 <= current_hour <= 11 or 14 <= current_hour <= 15:
                signal_points *= 1.1

            # Generate signal
            if signal_points >= 2.5:
                signal = 'BUY'
                confidence = min(0.85, 0.65 + (signal_points - 2.5) * 0.1)
                stop_loss = current_price * 0.999  # Very tight stop (0.1%)
                take_profit = current_price * 1.002  # Quick profit (0.2%)
            elif signal_points <= -2.5:
                signal = 'SELL'
                confidence = min(0.85, 0.65 + abs(signal_points + 2.5) * 0.1)
                stop_loss = current_price * 1.001
                take_profit = current_price * 0.998
            else:
                return self._no_signal("No scalping opportunity")

            return {
                'signal': signal,
                'confidence': float(confidence),
                'entry_price': float(current_price),
                'stop_loss': float(stop_loss),
                'take_profit': float(take_profit),
                'reason': '; '.join(reasons),
                'hold_time_minutes': self.max_hold_minutes,
                'indicators': {
                    'signal_points': float(signal_points),
                    'rsi_5': current_rsi,
                    'momentum': current_momentum,
                    'volume_ratio': current_volume / avg_volume if avg_volume > 0 else 0.0
                }
            }

        except Exception as e:
            logger.error(f"Error in scalping strategy analysis: {e}")
            return self._no_signal(f"Analysis error: {e}")

    def _no_signal(self, reason: str) -> Dict[str, Any]:
        """Return no signal result"""
        return {
            'signal': 'HOLD',
            'confidence': 0.0,
            'entry_price': 0.0,
            'stop_loss': 0.0,
            'take_profit': 0.0,
            'reason': reason
        }


class MLStrategy(BaseStrategy):
    """Machine Learning-based prediction strategy"""

    def __init__(self):
        super().__init__("ML Strategy")
        self.model: Optional[xgb.XGBClassifier] = None
        self.scaler = StandardScaler()
        self.feature_columns: List[str] = []
        self.is_trained = False
        self.retrain_interval = 100  # Retrain after 100 predictions
        self.prediction_count = 0

    def prepare_features(self, data: pd.DataFrame) -> pd.DataFrame:
        """Prepare features for ML model"""
        if data is None or len(data) < 50:
            return pd.DataFrame()

        try:
            df = data.copy()

            # Technical indicators as features
            df['sma_5'] = talib.SMA(df['Close'].values, 5)
            df['sma_10'] = talib.SMA(df['Close'].values, 10)
            df['sma_20'] = talib.SMA(df['Close'].values, 20)
            df['ema_5'] = talib.EMA(df['Close'].values, 5)
            df['ema_10'] = talib.EMA(df['Close'].values, 10)
            df['rsi'] = talib.RSI(df['Close'].values, 14)

            # MACD
            macd, macd_signal, macd_hist = talib.MACD(df['Close'].values)
            df['macd'] = macd
            df['macd_signal'] = macd_signal
            df['macd_hist'] = macd_hist

            # Bollinger Bands
            bb_upper, bb_middle, bb_lower = talib.BBANDS(df['Close'].values)
            df['bb_upper'] = bb_upper
            df['bb_middle'] = bb_middle
            df['bb_lower'] = bb_lower
            # avoid division by zero
            df['bb_position'] = (df['Close'] - bb_lower) / (bb_upper - bb_lower).replace(0, np.nan)

            # Price ratios
            df['price_sma5_ratio'] = df['Close'] / df['sma_5']
            df['price_sma20_ratio'] = df['Close'] / df['sma_20']
            df['volume_sma'] = talib.SMA(df['Volume'].values, 10)
            df['volume_ratio'] = df['Volume'] / df['volume_sma'].replace(0, np.nan)

            # Momentum indicators
            df['momentum'] = talib.MOM(df['Close'].values, 10)
            df['roc'] = talib.ROC(df['Close'].values, 10)

            # Volatility
            df['atr'] = talib.ATR(df['High'].values, df['Low'].values, df['Close'].values, 14)

            # Price change features
            df['price_change'] = df['Close'].pct_change()
            df['price_change_5'] = df['Close'].pct_change(5)

            # Target variable: next period return (for training)
            df['future_return'] = df['Close'].shift(-1) / df['Close'] - 1
            df['target'] = np.where(df['future_return'] > 0.01, 1, np.where(df['future_return'] < -0.01, -1, 0))

            # Select feature columns
            self.feature_columns = [
                'sma_5', 'sma_10', 'sma_20', 'ema_5', 'ema_10', 'rsi',
                'macd', 'macd_signal', 'macd_hist', 'bb_position',
                'price_sma5_ratio', 'price_sma20_ratio', 'volume_ratio',
                'momentum', 'roc', 'atr', 'price_change', 'price_change_5'
            ]

            # Drop NaN values
            df = df.dropna()

            return df

        except Exception as e:
            logger.error(f"Error preparing ML features: {e}")
            return pd.DataFrame()

    def train_model(self, data: pd.DataFrame) -> bool:
        """Train the ML model"""
        try:
            if data is None or len(data) < 100:
                logger.warning("Insufficient data for ML training")
                return False

            features_df = self.prepare_features(data)
            if features_df.empty:
                logger.error("No features prepared for ML training")
                return False

            X = features_df[self.feature_columns].values
            y = features_df['target'].values

            # Remove rows with NaN
            mask = ~np.isnan(X).any(axis=1) & ~np.isnan(y)
            X = X[mask]
            y = y[mask]

            if len(X) < 50:
                logger.warning("Insufficient clean data for ML training")
                return False

            # Scale features
            X_scaled = self.scaler.fit_transform(X)

            # Split data
            X_train, X_test, y_train, y_test = train_test_split(
                X_scaled, y, test_size=0.2, random_state=42, stratify=y
            )

            # Train XGBoost model
            self.model = xgb.XGBClassifier(
                n_estimators=100,
                max_depth=6,
                learning_rate=0.1,
                subsample=0.8,
                use_label_encoder=False,
                random_state=42,
                eval_metric='mlogloss'
            )

            self.model.fit(X_train, y_train)

            train_score = self.model.score(X_train, y_train)
            test_score = self.model.score(X_test, y_test)

            logger.info(f"ML Model trained - Train Score: {train_score:.3f}, Test Score: {test_score:.3f}")

            self.is_trained = True
            self.prediction_count = 0

            return True

        except Exception as e:
            logger.error(f"Error training ML model: {e}")
            return False

    def analyze(self, symbol: str, data: pd.DataFrame, market_data: Dict) -> Dict[str, Any]:
        """ML strategy analysis"""
        try:
            # Train or retrain if needed
            if not self.is_trained or self.prediction_count >= self.retrain_interval or self.model is None:
                logger.info("Training/retraining ML model...")
                success = self.train_model(data)
                if not success:
                    return self._no_signal("Model training failed")

            features_df = self.prepare_features(data)
            if features_df.empty:
                return self._no_signal("Cannot prepare features")

            latest_features = features_df[self.feature_columns].iloc[-1].values.reshape(1, -1)

            if np.isnan(latest_features).any():
                return self._no_signal("NaN values in features")

            latest_features_scaled = self.scaler.transform(latest_features)

            prediction = int(self.model.predict(latest_features_scaled)[0])
            prediction_proba = self.model.predict_proba(latest_features_scaled)[0]
            confidence = float(np.max(prediction_proba))

            self.prediction_count += 1

            current_price = float(data['Close'].iloc[-1])

            # Generate signal based on prediction
            if prediction == 1 and confidence > 0.6:  # Buy signal
                signal = 'BUY'
                stop_loss = current_price * 0.98
                take_profit = current_price * 1.03
            elif prediction == -1 and confidence > 0.6:
                signal = 'SELL'
                stop_loss = current_price * 1.02
                take_profit = current_price * 0.97
            else:
                return self._no_signal("Low ML confidence or neutral prediction")

            return {
                'signal': signal,
                'confidence': confidence,
                'entry_price': current_price,
                'stop_loss': stop_loss,
                'take_profit': take_profit,
                'reason': f'ML prediction: {prediction}, confidence: {confidence:.2f}',
                'indicators': {
                    'ml_prediction': prediction,
                    'ml_confidence': confidence,
                    'prediction_count': self.prediction_count,
                    'model_trained': self.is_trained
                }
            }

        except Exception as e:
            logger.error(f"Error in ML strategy analysis: {e}")
            return self._no_signal(f"ML analysis error: {e}")

    def _no_signal(self, reason: str) -> Dict[str, Any]:
        """Return no signal result"""
        return {
            'signal': 'HOLD',
            'confidence': 0.0,
            'entry_price': 0.0,
            'stop_loss': 0.0,
            'take_profit': 0.0,
            'reason': reason
        }


class SwingStrategy(BaseStrategy):
    """Multi-day swing trading strategy"""

    def __init__(self):
        super().__init__("Swing Strategy")
        self.lookback_period = 50

    def analyze(self, symbol: str, data: pd.DataFrame, market_data: Dict) -> Dict[str, Any]:
        """Swing strategy analysis"""
        if data is None or len(data) < self.lookback_period:
            return self._no_signal("Insufficient data")

        try:
            close_prices = data['Close'].values
            high_prices = data['High'].values
            low_prices = data['Low'].values

            # Longer-term indicators
            sma_20 = talib.SMA(close_prices, timeperiod=20)
            sma_50 = talib.SMA(close_prices, timeperiod=50)
            rsi_14 = talib.RSI(close_prices, timeperiod=14)

            # MACD
            macd_line, macd_signal, macd_hist = talib.MACD(close_prices)

            # ATR for stop loss
            atr = talib.ATR(high_prices, low_prices, close_prices, timeperiod=14)

            # Support and resistance levels
            support_level = float(np.min(low_prices[-20:]))
            resistance_level = float(np.max(high_prices[-20:]))

            current_price = float(close_prices[-1])
            current_sma_20 = float(sma_20[-1])
            current_sma_50 = float(sma_50[-1])
            current_rsi = float(rsi_14[-1])
            current_macd = float(macd_line[-1])
            current_macd_signal = float(macd_signal[-1])
            current_atr = float(atr[-1]) if len(atr) > 0 else 0.0

            signal_score = 0.0
            reasons: List[str] = []

            # Trend analysis
            if current_sma_20 > current_sma_50:
                signal_score += 1.0
                reasons.append("SMA 20 > 50 (uptrend)")
            else:
                signal_score -= 1.0
                reasons.append("SMA 20 < 50 (downtrend)")

            # Price vs MA
            if current_price > current_sma_20:
                signal_score += 0.5
                reasons.append("Price above SMA 20")
            else:
                signal_score -= 0.5
                reasons.append("Price below SMA 20")

            # RSI analysis
            if 40 <= current_rsi <= 60:
                signal_score += 0.5
            elif current_rsi < 35:
                signal_score += 1.0
                reasons.append("RSI oversold")
            elif current_rsi > 65:
                signal_score -= 1.0
                reasons.append("RSI overbought")

            # MACD analysis
            if current_macd > current_macd_signal:
                signal_score += 0.5
                reasons.append("MACD bullish")
            else:
                signal_score -= 0.5
                reasons.append("MACD bearish")

            # Support/Resistance analysis
            distance_to_support = (current_price - support_level) / current_price if current_price != 0 else 1.0
            distance_to_resistance = (resistance_level - current_price) / current_price if current_price != 0 else 1.0

            if distance_to_support < 0.02:
                signal_score += 1.0
                reasons.append("Near support level")
            elif distance_to_resistance < 0.02:
                signal_score -= 1.0
                reasons.append("Near resistance level")

            # Market sentiment
            market_sentiment = float(market_data.get('sentiment', {}).get('sentiment', 0))
            signal_score += market_sentiment

            # Generate signal
            if signal_score >= 2.0:
                signal = 'BUY'
                confidence = min(0.9, 0.6 + (signal_score - 2.0) * 0.15)
                stop_loss = current_price - (2 * current_atr)
                take_profit = current_price + (3 * current_atr)
            elif signal_score <= -2.0:
                signal = 'SELL'
                confidence = min(0.9, 0.6 + abs(signal_score + 2.0) * 0.15)
                stop_loss = current_price + (2 * current_atr)
                take_profit = current_price - (3 * current_atr)
            else:
                return self._no_signal("No strong swing signal")

            return {
                'signal': signal,
                'confidence': float(confidence),
                'entry_price': float(current_price),
                'stop_loss': float(stop_loss),
                'take_profit': float(take_profit),
                'reason': '; '.join(reasons),
                'indicators': {
                    'signal_score': float(signal_score),
                    'trend': 'up' if current_sma_20 > current_sma_50 else 'down',
                    'rsi': current_rsi,
                    'support': support_level,
                    'resistance': resistance_level,
                    'atr': current_atr
                }
            }

        except Exception as e:
            logger.error(f"Error in swing strategy analysis: {e}")
            return self._no_signal(f"Analysis error: {e}")

    def _no_signal(self, reason: str) -> Dict[str, Any]:
        """Return no signal result"""
        return {
            'signal': 'HOLD',
            'confidence': 0.0,
            'entry_price': 0.0,
            'stop_loss': 0.0,
            'take_profit': 0.0,
            'reason': reason
        }


class TradingEngine:
    """Main trading engine that orchestrates all strategies and execution"""

    def __init__(self, paper_mode: bool = True, initial_capital: float = 100000.0):
        self.paper_mode = paper_mode
        self.broker = ZerodhaAPI(paper_mode=paper_mode)
        self.risk_manager = RiskManager(initial_capital=initial_capital)
        self.market_analyzer = MarketAnalyzer()

        # Initialize strategies
        self.strategies: Dict[str, BaseStrategy] = {
            'intraday': IntradayStrategy(),
            'swing': SwingStrategy(),
            'scalping': ScalpingStrategy(),
            'ml': MLStrategy()
        }

        self.active_strategy = 'intraday'  # Default strategy
        self.running = False
        self.watchlist = get_nse_symbols()[:20] if callable(get_nse_symbols) else []
        # Performance tracking
        self.trades_today = 0
        self.daily_pnl = 0.0

        # Set paper trading balance if in paper mode
        if paper_mode:
            try:
                self.broker.set_paper_balance(initial_capital)
            except Exception as e:
                logger.warning(f"Could not set paper balance: {e}")

        logger.info(f"Trading Engine initialized - Mode: {'PAPER' if paper_mode else 'LIVE'}")

    async def start_trading(self):
        """Start the main trading loop"""
        self.running = True
        logger.info("Trading Engine started")

        try:
            while self.running:
                if not is_market_open():
                    logger.info("Market is closed. Waiting...")
                    await asyncio.sleep(60)
                    continue

                # Check risk limits
                risk_check = self.risk_manager.should_stop_trading()
                if risk_check.get('should_stop'):
                    logger.warning(f"Trading stopped due to risk limits: {risk_check.get('reasons')}")
                    break

                # Process watchlist
                await self.process_watchlist()

                # Update existing positions
                await self.update_positions()

                # Wait before next iteration
                await asyncio.sleep(30)

        except KeyboardInterrupt:
            logger.info("Trading stopped by user")
        except Exception as e:
            logger.error(f"Trading engine error: {e}")
        finally:
            self.running = False
            logger.info("Trading Engine stopped")

    async def process_watchlist(self):
        """Process all stocks in watchlist for trading opportunities"""
        for symbol in list(self.watchlist):
            try:
                await self.analyze_and_trade(symbol)
            except Exception as e:
                logger.error(f"Error processing {symbol}: {e}")
                continue

    async def analyze_and_trade(self, symbol: str):
        """Analyze a symbol and execute trades if conditions are met"""
        try:
            data = self.market_analyzer.data_provider.get_stock_data(
                symbol,
                period="5d",
                interval="5m"
            )

            if data is None or data.empty:
                return

            market_context = {
                'sentiment': self.market_analyzer.sentiment_analyzer.get_news_sentiment(symbol) if hasattr(self.market_analyzer, 'sentiment_analyzer') else {'sentiment': 0},
                'market_overview': self.market_analyzer.sentiment_analyzer.get_market_sentiment() if hasattr(self.market_analyzer, 'sentiment_analyzer') else {}
            }

            strategy = self.strategies.get(self.active_strategy)
            if strategy is None:
                logger.error(f"No strategy found: {self.active_strategy}")
                return

            signal = strategy.analyze(symbol, data, market_context)

            if not strategy.validate_signal(signal):
                return

            # Check existing positions for symbol
            existing_positions = [
                pos for pos in self.risk_manager.open_positions.values()
                if pos.get('symbol') == symbol
            ]

            if len(existing_positions) >= 2:
                return

            # Calculate position size
            position_info = self.risk_manager.calculate_position_size(
                entry_price=signal['entry_price'],
                stop_loss=signal['stop_loss'],
                symbol=symbol,
                strategy=self.active_strategy
            )

            if not position_info.get('approved', False):
                logger.debug(f"Position rejected for {symbol}: {position_info.get('reason')}")
                return

            # Place order
            order_result = self.broker.place_order(
                symbol=symbol,
                action=signal['signal'],
                quantity=position_info['quantity'],
                order_type='MARKET',
                stop_loss=signal['stop_loss'],
                take_profit=signal.get('take_profit', 0.0)
            )

            if order_result.get('status') == 'COMPLETE':
                # Add position to risk manager
                self.risk_manager.add_position(
                    symbol=symbol,
                    quantity=position_info['quantity'],
                    entry_price=signal['entry_price'],
                    stop_loss=signal['stop_loss'],
                    take_profit=signal.get('take_profit'),
                    strategy=self.active_strategy,
                    order_id=order_result.get('order_id')
                )

                logger.info(
                    f"✅ {signal['signal']} {position_info['quantity']} {symbol} @ ₹{signal['entry_price']:.2f} "
                    f"(Confidence: {signal.get('confidence', 0):.1%})"
                )

                self.trades_today += 1

        except Exception as e:
            logger.error(f"Error analyzing and trading {symbol}: {e}")

    async def update_positions(self):
        """Update all open positions with current market prices"""
        position_ids = list(self.risk_manager.open_positions.keys())

        for position_id in position_ids:
            try:
                position = self.risk_manager.open_positions[position_id]
                symbol = position.get('symbol')

                current_data = self.market_analyzer.data_provider.get_live_price(symbol)
                current_price = float(current_data.get('price', 0.0))

                if current_price == 0.0:
                    continue

                update_result = self.risk_manager.update_position(position_id, current_price)

                if update_result.get('success'):
                    triggers = update_result.get('triggers', {})
                    if triggers.get('should_close'):
                        close_order = self.broker.close_position(
                            symbol=symbol,
                            quantity=position.get('quantity', 0)
                        )
                        if close_order.get('status') == 'COMPLETE':
                            close_result = self.risk_manager.close_position(
                                position_id=position_id,
                                exit_price=current_price,
                                reason=triggers.get('exit_reason', 'Auto exit')
                            )
                            if close_result.get('success'):
                                trade = close_result.get('trade_record', {})
                                logger.info(
                                    f"🔄 CLOSED {symbol}: P&L ₹{trade.get('realized_pnl', 0):.2f} "
                                    f"({trade.get('pnl_percentage', 0):.1f}%) - {triggers.get('exit_reason')}"
                                )

            except Exception as e:
                logger.error(f"Error updating position {position_id}: {e}")
                continue

    def set_strategy(self, strategy_name: str):
        """Change active trading strategy"""
        if strategy_name in self.strategies:
            old_strategy = self.active_strategy
            self.active_strategy = strategy_name
            logger.info(f"Strategy changed: {old_strategy} → {strategy_name}")
        else:
            logger.error(f"Unknown strategy: {strategy_name}")

    def add_to_watchlist(self, symbols: List[str]):
        """Add symbols to watchlist"""
        for symbol in symbols:
            if symbol not in self.watchlist:
                self.watchlist.append(symbol)
                logger.info(f"Added {symbol} to watchlist")

    def remove_from_watchlist(self, symbols: List[str]):
        """Remove symbols from watchlist"""
        for symbol in symbols:
            if symbol in self.watchlist:
                self.watchlist.remove(symbol)
                logger.info(f"Removed {symbol} from watchlist")

    def get_dashboard_data(self) -> Dict[str, Any]:
        """Get real-time dashboard data"""
        try:
            portfolio_metrics = self.risk_manager.get_portfolio_metrics()
            positions = self.risk_manager.get_position_summary()
            from utils import data_manager
            recent_trades = data_manager.get_trades(days=1)
            market_overview = self.market_analyzer.get_market_overview() if hasattr(self.market_analyzer, 'get_market_overview') else {}

            dashboard = {
                'timestamp': datetime.now(),
                'mode': 'PAPER' if self.paper_mode else 'LIVE',
                'strategy': self.active_strategy,
                'running': self.running,
                'portfolio': portfolio_metrics,
                'positions': positions,
                'recent_trades': recent_trades.tail(10).to_dict('records') if (hasattr(recent_trades, 'empty') and not recent_trades.empty) else [],
                'market_overview': market_overview,
                'watchlist': self.watchlist,
                'trades_today': self.trades_today,
                'risk_status': self.risk_manager.should_stop_trading()
            }
            return dashboard

        except Exception as e:
            logger.error(f"Error getting dashboard data: {e}")
            return {
                'timestamp': datetime.now(),
                'error': str(e),
                'basic_info': {
                    'mode': 'PAPER' if self.paper_mode else 'LIVE',
                    'strategy': self.active_strategy,
                    'running': self.running
                }
            }

    def stop_trading(self):
        """Stop the trading engine"""
        self.running = False
        logger.info("Trading stop requested")

    def emergency_stop(self):
        """Emergency stop - close all positions immediately"""
        logger.warning("🚨 EMERGENCY STOP ACTIVATED")
        self.running = False
        closed_positions = []
        try:
            closed_positions = self.risk_manager.emergency_close_all_positions("Emergency stop")
        except Exception as e:
            logger.error(f"Error during emergency close: {e}")

        logger.warning(f"Emergency stop completed - {len(closed_positions)} positions closed")
        return closed_positions

    def get_strategy_performance(self) -> Dict[str, Any]:
        """Get performance breakdown by strategy"""
        try:
            from utils import data_manager
            trades_df = data_manager.get_trades(days=30)
            if trades_df is None or trades_df.empty:
                return {'error': 'No trades found'}

            strategy_performance: Dict[str, Any] = {}
            unique_strategies = trades_df['strategy'].unique() if 'strategy' in trades_df.columns else []

            for strategy in unique_strategies:
                strategy_trades = trades_df[trades_df['strategy'] == strategy]
                winning_trades = strategy_trades[strategy_trades['pnl'] > 0]
                losing_trades = strategy_trades[strategy_trades['pnl'] < 0]

                strategy_performance[strategy] = {
                    'total_trades': int(len(strategy_trades)),
                    'winning_trades': int(len(winning_trades)),
                    'losing_trades': int(len(losing_trades)),
                    'win_rate': float(len(winning_trades) / len(strategy_trades) * 100) if len(strategy_trades) > 0 else 0.0,
                    'total_pnl': float(strategy_trades['pnl'].sum()) if 'pnl' in strategy_trades.columns else 0.0,
                    'avg_pnl': float(strategy_trades['pnl'].mean()) if 'pnl' in strategy_trades.columns else 0.0,
                    'best_trade': float(strategy_trades['pnl'].max()) if 'pnl' in strategy_trades.columns else 0.0,
                    'worst_trade': float(strategy_trades['pnl'].min()) if 'pnl' in strategy_trades.columns else 0.0
                }

            return strategy_performance

        except Exception as e:
            logger.error(f"Error getting strategy performance: {e}")
            return {'error': str(e)}

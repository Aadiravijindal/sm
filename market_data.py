import asyncio
import yfinance as yf
import pandas as pd
import numpy as np
import requests
from datetime import datetime, timedelta
from typing import Dict, List, Optional, Any, Tuple
import talib
from bs4 import BeautifulSoup
import feedparser
from utils import logger, retry_on_failure
import warnings
warnings.filterwarnings('ignore')

class MarketDataProvider:
    """Comprehensive market data provider with multiple sources"""
    
    def __init__(self):
        self.cache = {}
        self.cache_timeout = 300  # 5 minutes cache
        logger.info("Market Data Provider initialized")
    
    @retry_on_failure(max_retries=3, delay=1.0)
    def get_stock_data(self, symbol: str, period: str = "1d", interval: str = "1m") -> pd.DataFrame:
        """Get stock price data from Yahoo Finance"""
        cache_key = f"{symbol}_{period}_{interval}"
        
        # Check cache
        if self._is_cache_valid(cache_key):
            return self.cache[cache_key]['data']
        
        try:
            # Add .NS suffix for NSE stocks
            yahoo_symbol = f"{symbol}.NS"
            
            stock = yf.Ticker(yahoo_symbol)
            data = stock.history(period=period, interval=interval)
            
            if data.empty:
                # Try without suffix
                stock = yf.Ticker(symbol)
                data = stock.history(period=period, interval=interval)
            
            if not data.empty:
                # Cache the data
                self.cache[cache_key] = {
                    'data': data,
                    'timestamp': datetime.now()
                }
                
                logger.debug(f"Retrieved {len(data)} records for {symbol}")
                return data
            else:
                logger.warning(f"No data found for {symbol}")
                return pd.DataFrame()
                
        except Exception as e:
            logger.error(f"Failed to get stock data for {symbol}: {e}")
            return pd.DataFrame()
    
    def _is_cache_valid(self, cache_key: str) -> bool:
        """Check if cached data is still valid"""
        if cache_key not in self.cache:
            return False
        
        cache_time = self.cache[cache_key]['timestamp']
        return (datetime.now() - cache_time).seconds < self.cache_timeout
    
    @retry_on_failure(max_retries=2, delay=2.0)
    def get_live_price(self, symbol: str) -> Dict[str, float]:
        """Get live price data"""
        try:
            yahoo_symbol = f"{symbol}.NS"
            stock = yf.Ticker(yahoo_symbol)
            
            # Get latest price info
            info = stock.info
            history = stock.history(period="1d", interval="1m").tail(1)
            
            if not history.empty:
                latest = history.iloc[-1]
                
                return {
                    'symbol': symbol,
                    'price': float(latest['Close']),
                    'open': float(latest['Open']),
                    'high': float(latest['High']),
                    'low': float(latest['Low']),
                    'volume': int(latest['Volume']),
                    'change': float(latest['Close'] - latest['Open']),
                    'change_percent': ((latest['Close'] - latest['Open']) / latest['Open']) * 100,
                    'timestamp': datetime.now()
                }
            else:
                # Fallback to basic info
                return {
                    'symbol': symbol,
                    'price': info.get('currentPrice', 0),
                    'open': info.get('open', 0),
                    'high': info.get('dayHigh', 0),
                    'low': info.get('dayLow', 0),
                    'volume': info.get('volume', 0),
                    'change': 0,
                    'change_percent': 0,
                    'timestamp': datetime.now()
                }
                
        except Exception as e:
            logger.error(f"Failed to get live price for {symbol}: {e}")
            return {
                'symbol': symbol,
                'price': 0,
                'open': 0,
                'high': 0,
                'low': 0,
                'volume': 0,
                'change': 0,
                'change_percent': 0,
                'timestamp': datetime.now()
            }
    
    def get_multiple_prices(self, symbols: List[str]) -> Dict[str, Dict]:
        """Get live prices for multiple symbols"""
        prices = {}
        
        for symbol in symbols:
            try:
                prices[symbol] = self.get_live_price(symbol)
            except Exception as e:
                logger.error(f"Failed to get price for {symbol}: {e}")
                continue
        
        return prices

class TechnicalAnalyzer:
    """Advanced technical analysis with multiple indicators"""
    
    def __init__(self):
        logger.info("Technical Analyzer initialized")
    
    def calculate_sma(self, data: pd.Series, period: int) -> pd.Series:
        """Calculate Simple Moving Average"""
        return talib.SMA(data.values, timeperiod=period)
    
    def calculate_ema(self, data: pd.Series, period: int) -> pd.Series:
        """Calculate Exponential Moving Average"""
        return talib.EMA(data.values, timeperiod=period)
    
    def calculate_rsi(self, data: pd.Series, period: int = 14) -> pd.Series:
        """Calculate Relative Strength Index"""
        return talib.RSI(data.values, timeperiod=period)
    
    def calculate_macd(self, data: pd.Series, fast: int = 12, slow: int = 26, signal: int = 9) -> Dict[str, pd.Series]:
        """Calculate MACD"""
        macd, macd_signal, macd_hist = talib.MACD(data.values, fastperiod=fast, slowperiod=slow, signalperiod=signal)
        
        return {
            'macd': macd,
            'signal': macd_signal,
            'histogram': macd_hist
        }
    
    def calculate_bollinger_bands(self, data: pd.Series, period: int = 20, std_dev: int = 2) -> Dict[str, pd.Series]:
        """Calculate Bollinger Bands"""
        upper, middle, lower = talib.BBANDS(data.values, timeperiod=period, nbdevup=std_dev, nbdevdn=std_dev)
        
        return {
            'upper': upper,
            'middle': middle,
            'lower': lower
        }
    
    def calculate_atr(self, high: pd.Series, low: pd.Series, close: pd.Series, period: int = 14) -> pd.Series:
        """Calculate Average True Range"""
        return talib.ATR(high.values, low.values, close.values, timeperiod=period)
    
    def calculate_vwap(self, high: pd.Series, low: pd.Series, close: pd.Series, volume: pd.Series) -> pd.Series:
        """Calculate Volume Weighted Average Price"""
        typical_price = (high + low + close) / 3
        vwap = (typical_price * volume).cumsum() / volume.cumsum()
        return vwap
    
    def detect_candlestick_patterns(self, open_prices: pd.Series, high: pd.Series, 
                                  low: pd.Series, close: pd.Series) -> Dict[str, pd.Series]:
        """Detect candlestick patterns"""
        patterns = {}
        
        # Doji
        patterns['doji'] = talib.CDLDOJI(open_prices.values, high.values, low.values, close.values)
        
        # Hammer
        patterns['hammer'] = talib.CDLHAMMER(open_prices.values, high.values, low.values, close.values)
        
        # Engulfing patterns
        patterns['bullish_engulfing'] = talib.CDLENGULFING(open_prices.values, high.values, low.values, close.values)
        
        # Morning/Evening Star
        patterns['morning_star'] = talib.CDLMORNINGSTAR(open_prices.values, high.values, low.values, close.values)
        patterns['evening_star'] = talib.CDLEVENINGSTAR(open_prices.values, high.values, low.values, close.values)
        
        # Shooting Star
        patterns['shooting_star'] = talib.CDLSHOOTINGSTAR(open_prices.values, high.values, low.values, close.values)
        
        return patterns
    
    def calculate_fibonacci_retracements(self, high: float, low: float) -> Dict[str, float]:
        """Calculate Fibonacci retracement levels"""
        diff = high - low
        
        return {
            'level_236': high - (0.236 * diff),
            'level_382': high - (0.382 * diff),
            'level_500': high - (0.500 * diff),
            'level_618': high - (0.618 * diff),
            'level_786': high - (0.786 * diff)
        }
    
    def analyze_trend(self, data: pd.DataFrame) -> Dict[str, Any]:
        """Comprehensive trend analysis"""
        if len(data) < 50:
            return {'trend': 'INSUFFICIENT_DATA', 'strength': 0}
        
        close_prices = data['Close']
        
        # Calculate moving averages
        sma_20 = self.calculate_sma(close_prices, 20)
        sma_50 = self.calculate_sma(close_prices, 50)
        ema_12 = self.calculate_ema(close_prices, 12)
        ema_26 = self.calculate_ema(close_prices, 26)
        
        # RSI
        rsi = self.calculate_rsi(close_prices)
        
        # MACD
        macd_data = self.calculate_macd(close_prices)
        
        # Current values
        current_price = close_prices.iloc[-1]
        current_sma_20 = sma_20[-1] if not np.isnan(sma_20[-1]) else 0
        current_sma_50 = sma_50[-1] if not np.isnan(sma_50[-1]) else 0
        current_rsi = rsi[-1] if not np.isnan(rsi[-1]) else 50
        current_macd = macd_data['macd'][-1] if not np.isnan(macd_data['macd'][-1]) else 0
        current_signal = macd_data['signal'][-1] if not np.isnan(macd_data['signal'][-1]) else 0
        
        # Trend determination
        trend_signals = []
        
        # Price vs MA signals
        if current_price > current_sma_20:
            trend_signals.append(1)
        else:
            trend_signals.append(-1)
        
        if current_price > current_sma_50:
            trend_signals.append(1)
        else:
            trend_signals.append(-1)
        
        # MA crossover
        if current_sma_20 > current_sma_50:
            trend_signals.append(1)
        else:
            trend_signals.append(-1)
        
        # RSI signals
        if current_rsi > 60:
            trend_signals.append(1)
        elif current_rsi < 40:
            trend_signals.append(-1)
        else:
            trend_signals.append(0)
        
        # MACD signals
        if current_macd > current_signal:
            trend_signals.append(1)
        else:
            trend_signals.append(-1)
        
        # Calculate trend strength
        trend_score = sum(trend_signals)
        max_possible_score = len([s for s in trend_signals if s != 0])
        
        if max_possible_score > 0:
            trend_strength = abs(trend_score) / max_possible_score
        else:
            trend_strength = 0
        
        # Determine overall trend
        if trend_score > 2:
            overall_trend = 'BULLISH'
        elif trend_score < -2:
            overall_trend = 'BEARISH'
        else:
            overall_trend = 'SIDEWAYS'
        
        return {
            'trend': overall_trend,
            'strength': trend_strength,
            'score': trend_score,
            'indicators': {
                'rsi': current_rsi,
                'macd': current_macd,
                'macd_signal': current_signal,
                'sma_20': current_sma_20,
                'sma_50': current_sma_50,
                'price': current_price
            },
            'signals': {
                'rsi_overbought': current_rsi > 70,
                'rsi_oversold': current_rsi < 30,
                'macd_bullish': current_macd > current_signal,
                'price_above_sma20': current_price > current_sma_20,
                'price_above_sma50': current_price > current_sma_50
            }
        }

class SentimentAnalyzer:
    """News and social sentiment analysis"""
    
    def __init__(self):
        self.news_sources = [
            'https://economictimes.indiatimes.com/markets/rssfeeds/1977021501.cms',
            'https://www.moneycontrol.com/rss/business.xml',
            'https://www.livemint.com/rss/markets'
        ]
        logger.info("Sentiment Analyzer initialized")
    
    @retry_on_failure(max_retries=2, delay=1.0)
    def get_news_sentiment(self, symbol: str = None) -> Dict[str, Any]:
        """Get news sentiment analysis"""
        try:
            all_articles = []
            
            # Fetch from multiple sources
            for source in self.news_sources:
                try:
                    feed = feedparser.parse(source)
                    
                    for entry in feed.entries[:5]:  # Get last 5 articles from each source
                        article = {
                            'title': entry.title,
                            'summary': entry.get('summary', ''),
                            'published': entry.get('published', ''),
                            'source': source
                        }
                        
                        # Filter by symbol if specified
                        if symbol:
                            if symbol.upper() in article['title'].upper() or symbol.upper() in article['summary'].upper():
                                all_articles.append(article)
                        else:
                            all_articles.append(article)
                
                except Exception as e:
                    logger.warning(f"Failed to fetch from {source}: {e}")
                    continue
            
            # Simple sentiment scoring
            sentiment_score = self._calculate_sentiment_score(all_articles)
            
            return {
                'sentiment': sentiment_score,
                'articles_count': len(all_articles),
                'articles': all_articles[:10],  # Return top 10
                'timestamp': datetime.now()
            }
        
        except Exception as e:
            logger.error(f"Failed to get news sentiment: {e}")
            return {
                'sentiment': 0.0,
                'articles_count': 0,
                'articles': [],
                'timestamp': datetime.now()
            }
    
    def _calculate_sentiment_score(self, articles: List[Dict]) -> float:
        """Calculate simple sentiment score from articles"""
        if not articles:
            return 0.0
        
        positive_words = [
            'rise', 'gain', 'up', 'surge', 'rally', 'bull', 'positive', 'growth',
            'increase', 'strong', 'buy', 'profit', 'high', 'boost', 'recover'
        ]
        
        negative_words = [
            'fall', 'drop', 'down', 'decline', 'bear', 'negative', 'loss',
            'decrease', 'weak', 'sell', 'low', 'crash', 'slump', 'worry'
        ]
        
        total_score = 0
        total_words = 0
        
        for article in articles:
            text = (article['title'] + ' ' + article['summary']).lower()
            words = text.split()
            
            article_score = 0
            for word in words:
                if word in positive_words:
                    article_score += 1
                elif word in negative_words:
                    article_score -= 1
            
            total_score += article_score
            total_words += len(words)
        
        # Normalize score
        if total_words > 0:
            normalized_score = total_score / len(articles)
            return max(-1.0, min(1.0, normalized_score / 10))  # Scale to -1 to 1
        
        return 0.0
    
    @retry_on_failure(max_retries=2, delay=2.0)
    def get_market_sentiment(self) -> Dict[str, Any]:
        """Get overall market sentiment"""
        try:
            # Get general market news
            market_sentiment = self.get_news_sentiment()
            
            # Add market indicators sentiment
            market_data = MarketDataProvider()
            
            # Get NIFTY data for market sentiment
            nifty_data = market_data.get_stock_data("^NSEI", period="5d", interval="1d")
            
            if not nifty_data.empty:
                recent_change = ((nifty_data['Close'].iloc[-1] - nifty_data['Close'].iloc[-2]) / nifty_data['Close'].iloc[-2]) * 100
                
                # Market momentum sentiment
                if recent_change > 1:
                    market_momentum = 'POSITIVE'
                elif recent_change < -1:
                    market_momentum = 'NEGATIVE'
                else:
                    market_momentum = 'NEUTRAL'
                
                market_sentiment['market_momentum'] = market_momentum
                market_sentiment['nifty_change'] = recent_change
            
            return market_sentiment
        
        except Exception as e:
            logger.error(f"Failed to get market sentiment: {e}")
            return {
                'sentiment': 0.0,
                'market_momentum': 'NEUTRAL',
                'nifty_change': 0.0,
                'articles_count': 0,
                'timestamp': datetime.now()
            }

class FundamentalAnalyzer:
    """Fundamental analysis for stocks"""
    
    def __init__(self):
        logger.info("Fundamental Analyzer initialized")
    
    @retry_on_failure(max_retries=2, delay=2.0)
    def get_fundamental_data(self, symbol: str) -> Dict[str, Any]:
        """Get fundamental data for a stock"""
        try:
            yahoo_symbol = f"{symbol}.NS"
            stock = yf.Ticker(yahoo_symbol)
            info = stock.info
            
            fundamental_metrics = {
                'pe_ratio': info.get('trailingPE', 0),
                'forward_pe': info.get('forwardPE', 0),
                'pb_ratio': info.get('priceToBook', 0),
                'debt_to_equity': info.get('debtToEquity', 0),
                'roe': info.get('returnOnEquity', 0),
                'roa': info.get('returnOnAssets', 0),
                'current_ratio': info.get('currentRatio', 0),
                'quick_ratio': info.get('quickRatio', 0),
                'eps': info.get('trailingEps', 0),
                'book_value': info.get('bookValue', 0),
                'dividend_yield': info.get('dividendYield', 0),
                'market_cap': info.get('marketCap', 0),
                'revenue_growth': info.get('revenueGrowth', 0),
                'earnings_growth': info.get('earningsGrowth', 0),
                'profit_margin': info.get('profitMargins', 0),
                'operating_margin': info.get('operatingMargins', 0),
                'symbol': symbol,
                'company_name': info.get('longName', symbol),
                'sector': info.get('sector', 'Unknown'),
                'industry': info.get('industry', 'Unknown'),
                'timestamp': datetime.now()
            }
            
            # Calculate fundamental score
            fundamental_metrics['score'] = self._calculate_fundamental_score(fundamental_metrics)
            
            return fundamental_metrics
        
        except Exception as e:
            logger.error(f"Failed to get fundamental data for {symbol}: {e}")
            return {
                'symbol': symbol,
                'score': 0.0,
                'timestamp': datetime.now()
            }
    
    def _calculate_fundamental_score(self, metrics: Dict[str, Any]) -> float:
        """Calculate a fundamental strength score (0-100)"""
        score = 50  # Base score
        
        try:
            # PE Ratio scoring (lower is better, but not too low)
            pe_ratio = metrics.get('pe_ratio', 0)
            if 10 < pe_ratio < 25:
                score += 10
            elif 5 < pe_ratio <= 10:
                score += 5
            elif pe_ratio > 30:
                score -= 10
            
            # PB Ratio scoring
            pb_ratio = metrics.get('pb_ratio', 0)
            if 1 < pb_ratio < 3:
                score += 5
            elif pb_ratio > 5:
                score -= 5
            
            # ROE scoring (higher is better)
            roe = metrics.get('roe', 0)
            if roe > 0.15:  # 15%+
                score += 15
            elif roe > 0.10:  # 10-15%
                score += 10
            elif roe > 0.05:  # 5-10%
                score += 5
            elif roe < 0:
                score -= 10
            
            # Debt to Equity scoring (lower is better)
            debt_to_equity = metrics.get('debt_to_equity', 0)
            if debt_to_equity < 0.5:
                score += 10
            elif debt_to_equity > 1.0:
                score -= 10
            
            # Current Ratio scoring
            current_ratio = metrics.get('current_ratio', 0)
            if 1.5 < current_ratio < 3:
                score += 5
            elif current_ratio < 1:
                score -= 10
            
            # Profit Margin scoring
            profit_margin = metrics.get('profit_margin', 0)
            if profit_margin > 0.10:  # 10%+
                score += 10
            elif profit_margin > 0.05:  # 5-10%
                score += 5
            elif profit_margin < 0:
                score -= 15
            
            # Revenue Growth scoring
            revenue_growth = metrics.get('revenue_growth', 0)
            if revenue_growth > 0.15:  # 15%+
                score += 10
            elif revenue_growth > 0.05:  # 5-15%
                score += 5
            elif revenue_growth < 0:
                score -= 10
            
        except Exception as e:
            logger.warning(f"Error calculating fundamental score: {e}")
        
        return max(0, min(100, score))

class EventAnalyzer:
    """Economic and corporate event analysis"""
    
    def __init__(self):
        self.economic_events = []
        logger.info("Event Analyzer initialized")
    
    def get_upcoming_events(self, symbol: str = None) -> List[Dict[str, Any]]:
        """Get upcoming events that might affect the market"""
        events = []
        
        # Economic events
        events.extend(self._get_economic_events())
        
        # Corporate events for specific symbol
        if symbol:
            events.extend(self._get_corporate_events(symbol))
        
        # Sort by date
        events.sort(key=lambda x: x.get('date', datetime.now()))
        
        return events
    
    def _get_economic_events(self) -> List[Dict[str, Any]]:
        """Get major economic events"""
        # This would typically connect to an economic calendar API
        # For now, we'll return some common recurring events
        
        current_date = datetime.now()
        events = []
        
        # RBI Policy events (typically every 2 months)
        next_rbi_date = current_date.replace(day=1) + timedelta(days=32)
        next_rbi_date = next_rbi_date.replace(day=1, hour=10, minute=0, second=0, microsecond=0)
        
        events.append({
            'type': 'RBI_POLICY',
            'title': 'RBI Monetary Policy Committee Meeting',
            'date': next_rbi_date,
            'impact': 'HIGH',
            'description': 'RBI interest rate decision and policy statement'
        })
        
        # Budget events
        budget_date = datetime(current_date.year, 2, 1, 11, 0)  # Feb 1st
        if budget_date < current_date:
            budget_date = budget_date.replace(year=current_date.year + 1)
        
        events.append({
            'type': 'BUDGET',
            'title': 'Union Budget',
            'date': budget_date,
            'impact': 'HIGH',
            'description': 'Annual Union Budget presentation'
        })
        
        # GDP data (quarterly)
        events.append({
            'type': 'GDP_DATA',
            'title': 'GDP Data Release',
            'date': current_date + timedelta(days=30),
            'impact': 'MEDIUM',
            'description': 'Quarterly GDP growth data'
        })
        
        return events
    
    def _get_corporate_events(self, symbol: str) -> List[Dict[str, Any]]:
        """Get corporate events for a specific symbol"""
        events = []
        
        try:
            yahoo_symbol = f"{symbol}.NS"
            stock = yf.Ticker(yahoo_symbol)
            calendar = stock.calendar
            
            if calendar is not None and not calendar.empty:
                for date, event_data in calendar.iterrows():
                    events.append({
                        'type': 'EARNINGS',
                        'symbol': symbol,
                        'title': f'{symbol} Earnings',
                        'date': date,
                        'impact': 'HIGH',
                        'description': f'Quarterly earnings announcement for {symbol}'
                    })
        
        except Exception as e:
            logger.warning(f"Failed to get corporate events for {symbol}: {e}")
        
        return events
    
    def analyze_event_impact(self, event: Dict[str, Any], symbol: str = None) -> Dict[str, Any]:
        """Analyze potential market impact of an event"""
        
        impact_analysis = {
            'event': event,
            'predicted_impact': 'NEUTRAL',
            'confidence': 0.5,
            'recommendation': 'HOLD',
            'analysis': ''
        }
        
        event_type = event.get('type', '')
        
        if event_type == 'RBI_POLICY':
            impact_analysis.update({
                'predicted_impact': 'HIGH',
                'confidence': 0.8,
                'analysis': 'RBI policy decisions significantly impact interest-sensitive sectors like banking, real estate, and auto.'
            })
        
        elif event_type == 'EARNINGS':
            impact_analysis.update({
                'predicted_impact': 'HIGH',
                'confidence': 0.9,
                'analysis': f'Earnings announcement for {symbol} will directly impact stock price based on results vs expectations.'
            })
        
        elif event_type == 'BUDGET':
            impact_analysis.update({
                'predicted_impact': 'HIGH',
                'confidence': 0.7,
                'analysis': 'Budget announcements can significantly impact sector allocations and market sentiment.'
            })
        
        return impact_analysis

class MarketAnalyzer:
    """Comprehensive market analysis combining all data sources"""
    
    def __init__(self):
        self.data_provider = MarketDataProvider()
        self.technical_analyzer = TechnicalAnalyzer()
        self.sentiment_analyzer = SentimentAnalyzer()
        self.fundamental_analyzer = FundamentalAnalyzer()
        self.event_analyzer = EventAnalyzer()
        
        logger.info("Market Analyzer initialized")
    
    def analyze_stock(self, symbol: str, timeframes: List[str] = None) -> Dict[str, Any]:
        """Comprehensive stock analysis"""
        if timeframes is None:
            timeframes = ["1d", "5d", "1mo"]
        
        analysis = {
            'symbol': symbol,
            'timestamp': datetime.now(),
            'technical': {},
            'fundamental': {},
            'sentiment': {},
            'events': {},
            'overall_signal': 'NEUTRAL',
            'confidence': 0.0,
            'recommendation': 'HOLD'
        }
        
        try:
            # Technical Analysis for multiple timeframes
            for timeframe in timeframes:
                data = self.data_provider.get_stock_data(symbol, period=timeframe, interval="1h" if timeframe == "1d" else "1d")
                
                if not data.empty:
                    trend_analysis = self.technical_analyzer.analyze_trend(data)
                    analysis['technical'][timeframe] = trend_analysis
            
            # Fundamental Analysis
            analysis['fundamental'] = self.fundamental_analyzer.get_fundamental_data(symbol)
            
            # Sentiment Analysis
            analysis['sentiment'] = self.sentiment_analyzer.get_news_sentiment(symbol)
            
            # Event Analysis
            upcoming_events = self.event_analyzer.get_upcoming_events(symbol)
            analysis['events'] = {
                'upcoming': upcoming_events[:5],  # Next 5 events
                'impact_analysis': [self.event_analyzer.analyze_event_impact(event, symbol) for event in upcoming_events[:3]]
            }
            
            # Calculate overall signal
            analysis.update(self._calculate_overall_signal(analysis))
            
        except Exception as e:
            logger.error(f"Failed to analyze stock {symbol}: {e}")
        
        return analysis
    
    def _calculate_overall_signal(self, analysis: Dict[str, Any]) -> Dict[str, Any]:
        """Calculate overall trading signal from all analyses"""
        signals = []
        weights = []
        
        # Technical signals (40% weight)
        technical_data = analysis.get('technical', {})
        if technical_data:
            technical_score = 0
            technical_count = 0
            
            for timeframe, tech_analysis in technical_data.items():
                if tech_analysis.get('trend') == 'BULLISH':
                    technical_score += tech_analysis.get('strength', 0)
                elif tech_analysis.get('trend') == 'BEARISH':
                    technical_score -= tech_analysis.get('strength', 0)
                technical_count += 1
            
            if technical_count > 0:
                avg_technical = technical_score / technical_count
                signals.append(avg_technical)
                weights.append(0.4)
        
        # Fundamental signals (30% weight)
        fundamental_data = analysis.get('fundamental', {})
        if fundamental_data.get('score', 0) > 0:
            fund_score = (fundamental_data['score'] - 50) / 50  # Normalize to -1 to 1
            signals.append(fund_score)
            weights.append(0.3)
        
        # Sentiment signals (20% weight)
        sentiment_data = analysis.get('sentiment', {})
        if 'sentiment' in sentiment_data:
            signals.append(sentiment_data['sentiment'])
            weights.append(0.2)
        
        # Event signals (10% weight)
        events_data = analysis.get('events', {})
        event_impact = 0
        if events_data.get('impact_analysis'):
            for event_analysis in events_data['impact_analysis']:
                if event_analysis.get('predicted_impact') == 'HIGH':
                    # This is a simplified approach - in reality, we'd need more sophisticated event impact modeling
                    event_impact += 0.1
        
        if event_impact != 0:
            signals.append(min(1.0, max(-1.0, event_impact)))
            weights.append(0.1)
        
        # Calculate weighted average
        if signals and weights:
            overall_score = sum(signal * weight for signal, weight in zip(signals, weights)) / sum(weights)
            confidence = min(1.0, sum(weights))
            
            # Determine signal and recommendation
            if overall_score > 0.3:
                overall_signal = 'BULLISH'
                recommendation = 'BUY'
            elif overall_score < -0.3:
                overall_signal = 'BEARISH'
                recommendation = 'SELL'
            else:
                overall_signal = 'NEUTRAL'
                recommendation = 'HOLD'
        else:
            overall_score = 0.0
            confidence = 0.0
            overall_signal = 'NEUTRAL'
            recommendation = 'HOLD'
        
        return {
            'overall_signal': overall_signal,
            'confidence': confidence,
            'recommendation': recommendation,
            'score': overall_score,
            'signal_breakdown': {
                'technical': signals[0] if len(signals) > 0 else 0,
                'fundamental': signals[1] if len(signals) > 1 else 0,
                'sentiment': signals[2] if len(signals) > 2 else 0,
                'events': signals[3] if len(signals) > 3 else 0
            }
        }
    
    def get_market_overview(self) -> Dict[str, Any]:
        """Get overall market overview"""
        overview = {
            'timestamp': datetime.now(),
            'market_sentiment': {},
            'top_movers': {},
            'sector_performance': {},
            'market_indices': {}
        }
        
        try:
            # Market sentiment
            overview['market_sentiment'] = self.sentiment_analyzer.get_market_sentiment()
            
            # Get major indices
            indices = ['NIFTY', 'SENSEX', 'BANKNIFTY']
            index_symbols = ['^NSEI', '^BSESN', '^NSEBANK']
            
            for idx, symbol in zip(indices, index_symbols):
                try:
                    data = self.data_provider.get_live_price(symbol.replace('^', ''))
                    overview['market_indices'][idx] = data
                except:
                    continue
            
            # Get top performing stocks (simplified - would need real market data)
            from utils import get_nse_symbols
            sample_stocks = get_nse_symbols()[:10]  # Sample top 10
            
            gainers = []
            losers = []
            
            for stock in sample_stocks:
                try:
                    price_data = self.data_provider.get_live_price(stock)
                    if price_data['change_percent'] > 2:
                        gainers.append(price_data)
                    elif price_data['change_percent'] < -2:
                        losers.append(price_data)
                except:
                    continue
            
            overview['top_movers'] = {
                'gainers': sorted(gainers, key=lambda x: x['change_percent'], reverse=True)[:5],
                'losers': sorted(losers, key=lambda x: x['change_percent'])[:5]
            }
            
        except Exception as e:
            logger.error(f"Failed to get market overview: {e}")
        
        return overview
    
    def screen_stocks(self, criteria: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Screen stocks based on given criteria"""
        from utils import get_nse_symbols
        
        all_stocks = get_nse_symbols()
        screened_stocks = []
        
        for symbol in all_stocks[:20]:  # Limit for demo
            try:
                analysis = self.analyze_stock(symbol, timeframes=["5d"])
                
                # Apply screening criteria
                if self._meets_criteria(analysis, criteria):
                    screened_stocks.append({
                        'symbol': symbol,
                        'analysis': analysis,
                        'score': analysis.get('score', 0)
                    })
            
            except Exception as e:
                logger.warning(f"Failed to screen {symbol}: {e}")
                continue
        
        # Sort by score
        screened_stocks.sort(key=lambda x: x['score'], reverse=True)
        return screened_stocks
    
    def _meets_criteria(self, analysis: Dict[str, Any], criteria: Dict[str, Any]) -> bool:
        """Check if stock meets screening criteria"""
        try:
            # Technical criteria
            if 'min_rsi' in criteria:
                rsi = analysis.get('technical', {}).get('5d', {}).get('indicators', {}).get('rsi', 50)
                if rsi < criteria['min_rsi']:
                    return False
            
            if 'max_rsi' in criteria:
                rsi = analysis.get('technical', {}).get('5d', {}).get('indicators', {}).get('rsi', 50)
                if rsi > criteria['max_rsi']:
                    return False
            
            # Fundamental criteria
            if 'max_pe' in criteria:
                pe = analysis.get('fundamental', {}).get('pe_ratio', 0)
                if pe > criteria['max_pe'] and pe > 0:
                    return False
            
            if 'min_roe' in criteria:
                roe = analysis.get('fundamental', {}).get('roe', 0)
                if roe < criteria['min_roe']:
                    return False
            
            # Overall signal criteria
            if 'signal' in criteria:
                if analysis.get('overall_signal') != criteria['signal']:
                    return False
            
            return True
        
        except Exception as e:
            logger.warning(f"Error checking criteria: {e}")
            return False
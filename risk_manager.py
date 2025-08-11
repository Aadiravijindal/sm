import pandas as pd
import numpy as np
from datetime import datetime, timedelta
from typing import Dict, List, Optional, Any, Tuple
from utils import logger, config_manager, data_manager, calculate_position_size
import math

class RiskManager:
    """Comprehensive risk management system"""
    
    def __init__(self, initial_capital: float = 100000.0):
        self.initial_capital = initial_capital
        self.current_capital = initial_capital
        self.max_positions = config_manager.get('max_positions', 10)
        self.risk_per_trade = config_manager.get('risk_per_trade', 0.02)  # 2% risk per trade
        self.max_daily_loss = config_manager.get('max_daily_loss', 0.05)  # 5% max daily loss
        self.max_drawdown = 0.20  # 20% maximum drawdown
        
        self.daily_pnl = 0.0
        self.total_pnl = 0.0
        self.current_drawdown = 0.0
        self.peak_capital = initial_capital
        
        self.open_positions = {}
        self.daily_trades = 0
        self.max_daily_trades = 50
        
        logger.info(f"Risk Manager initialized with ₹{initial_capital:,.2f} capital")
    
    def calculate_position_size(self, entry_price: float, stop_loss: float, 
                              symbol: str, strategy: str = "default") -> Dict[str, Any]:
        """Calculate optimal position size based on risk management rules"""
        
        try:
            # Calculate risk per share
            risk_per_share = abs(entry_price - stop_loss)
            
            if risk_per_share == 0:
                return {
                    'quantity': 0,
                    'risk_amount': 0,
                    'position_value': 0,
                    'approved': False,
                    'reason': 'Zero risk per share - invalid stop loss'
                }
            
            # Calculate maximum risk amount for this trade
            max_risk_amount = self.current_capital * self.risk_per_trade
            
            # Calculate base position size
            base_quantity = int(max_risk_amount / risk_per_share)
            
            # Apply strategy-specific adjustments
            strategy_multiplier = self._get_strategy_multiplier(strategy)
            adjusted_quantity = int(base_quantity * strategy_multiplier)
            
            # Ensure minimum quantity
            final_quantity = max(1, adjusted_quantity)
            
            # Calculate actual values
            position_value = final_quantity * entry_price
            actual_risk = final_quantity * risk_per_share
            
            # Risk checks
            risk_check = self._perform_risk_checks(
                symbol=symbol,
                quantity=final_quantity,
                position_value=position_value,
                risk_amount=actual_risk
            )
            
            return {
                'quantity': final_quantity if risk_check['approved'] else 0,
                'risk_amount': actual_risk,
                'position_value': position_value,
                'risk_percentage': (actual_risk / self.current_capital) * 100,
                'approved': risk_check['approved'],
                'reason': risk_check.get('reason', 'Position approved'),
                'strategy_multiplier': strategy_multiplier
            }
            
        except Exception as e:
            logger.error(f"Error calculating position size: {e}")
            return {
                'quantity': 0,
                'risk_amount': 0,
                'position_value': 0,
                'approved': False,
                'reason': f'Calculation error: {e}'
            }
    
    def _get_strategy_multiplier(self, strategy: str) -> float:
        """Get position size multiplier based on strategy"""
        strategy_multipliers = {
            'scalping': 0.5,    # Smaller positions for scalping
            'intraday': 1.0,    # Standard size
            'swing': 1.5,       # Larger positions for swing trading
            'positional': 2.0,  # Largest positions for long-term
            'default': 1.0
        }
        
        return strategy_multipliers.get(strategy.lower(), 1.0)
    
    def _perform_risk_checks(self, symbol: str, quantity: int, 
                           position_value: float, risk_amount: float) -> Dict[str, Any]:
        """Perform comprehensive risk checks"""
        
        # Check 1: Maximum positions limit
        if len(self.open_positions) >= self.max_positions:
            return {
                'approved': False,
                'reason': f'Maximum positions limit ({self.max_positions}) reached'
            }
        
        # Check 2: Daily loss limit
        if self.daily_pnl + risk_amount < -(self.current_capital * self.max_daily_loss):
            return {
                'approved': False,
                'reason': f'Would exceed daily loss limit of {self.max_daily_loss*100:.1f}%'
            }
        
        # Check 3: Available capital
        if position_value > self.current_capital * 0.8:  # Don't use more than 80% of capital in one position
            return {
                'approved': False,
                'reason': 'Position too large relative to available capital'
            }
        
        # Check 4: Daily trades limit
        if self.daily_trades >= self.max_daily_trades:
            return {
                'approved': False,
                'reason': f'Daily trades limit ({self.max_daily_trades}) reached'
            }
        
        # Check 5: Maximum drawdown
        if self.current_drawdown >= self.max_drawdown:
            return {
                'approved': False,
                'reason': f'Maximum drawdown limit ({self.max_drawdown*100:.1f}%) reached'
            }
        
        # Check 6: Duplicate symbol check (optional - allow multiple positions in same symbol)
        symbol_positions = sum(1 for pos in self.open_positions.values() if pos['symbol'] == symbol)
        if symbol_positions >= 3:  # Max 3 positions per symbol
            return {
                'approved': False,
                'reason': f'Maximum positions per symbol (3) reached for {symbol}'
            }
        
        return {
            'approved': True,
            'reason': 'All risk checks passed'
        }
    
    def add_position(self, symbol: str, quantity: int, entry_price: float,
                    stop_loss: float, take_profit: float = None, 
                    strategy: str = "default", order_id: str = None) -> bool:
        """Add a new position to risk tracking"""
        
        try:
            position_id = order_id or f"{symbol}_{datetime.now().strftime('%H%M%S')}"
            
            position = {
                'position_id': position_id,
                'symbol': symbol,
                'quantity': quantity,
                'entry_price': entry_price,
                'current_price': entry_price,
                'stop_loss': stop_loss,
                'take_profit': take_profit,
                'strategy': strategy,
                'entry_time': datetime.now(),
                'unrealized_pnl': 0.0,
                'max_adverse_excursion': 0.0,
                'max_favorable_excursion': 0.0,
                'risk_amount': abs(quantity * (entry_price - stop_loss))
            }
            
            self.open_positions[position_id] = position
            self.daily_trades += 1
            
            logger.info(f"Position added: {symbol} x{quantity} @ ₹{entry_price:.2f}")
            return True
            
        except Exception as e:
            logger.error(f"Error adding position: {e}")
            return False
    
    def update_position(self, position_id: str, current_price: float) -> Dict[str, Any]:
        """Update position with current market price"""
        
        if position_id not in self.open_positions:
            return {'success': False, 'reason': 'Position not found'}
        
        try:
            position = self.open_positions[position_id]
            
            # Update current price
            position['current_price'] = current_price
            
            # Calculate unrealized PnL
            pnl = (current_price - position['entry_price']) * position['quantity']
            position['unrealized_pnl'] = pnl
            
            # Update maximum adverse/favorable excursions
            if pnl < position['max_adverse_excursion']:
                position['max_adverse_excursion'] = pnl
            
            if pnl > position['max_favorable_excursion']:
                position['max_favorable_excursion'] = pnl
            
            # Check stop loss and take profit triggers
            triggers = self._check_exit_triggers(position)
            
            return {
                'success': True,
                'position': position,
                'triggers': triggers,
                'pnl': pnl
            }
            
        except Exception as e:
            logger.error(f"Error updating position {position_id}: {e}")
            return {'success': False, 'reason': f'Update error: {e}'}
    
    def _check_exit_triggers(self, position: Dict[str, Any]) -> Dict[str, Any]:
        """Check if position should be closed based on stop loss or take profit"""
        
        triggers = {
            'stop_loss_hit': False,
            'take_profit_hit': False,
            'trailing_stop_hit': False,
            'should_close': False,
            'exit_reason': None
        }
        
        current_price = position['current_price']
        entry_price = position['entry_price']
        quantity = position['quantity']
        
        # Long position checks
        if quantity > 0:
            # Stop loss check
            if current_price <= position['stop_loss']:
                triggers.update({
                    'stop_loss_hit': True,
                    'should_close': True,
                    'exit_reason': 'Stop loss triggered'
                })
            
            # Take profit check
            if position.get('take_profit') and current_price >= position['take_profit']:
                triggers.update({
                    'take_profit_hit': True,
                    'should_close': True,
                    'exit_reason': 'Take profit triggered'
                })
        
        # Short position checks
        else:
            # Stop loss check (for short positions)
            if current_price >= position['stop_loss']:
                triggers.update({
                    'stop_loss_hit': True,
                    'should_close': True,
                    'exit_reason': 'Stop loss triggered'
                })
            
            # Take profit check (for short positions)
            if position.get('take_profit') and current_price <= position['take_profit']:
                triggers.update({
                    'take_profit_hit': True,
                    'should_close': True,
                    'exit_reason': 'Take profit triggered'
                })
        
        return triggers
    
    def close_position(self, position_id: str, exit_price: float, 
                      reason: str = "Manual close") -> Dict[str, Any]:
        """Close a position and update capital"""
        
        if position_id not in self.open_positions:
            return {'success': False, 'reason': 'Position not found'}
        
        try:
            position = self.open_positions[position_id]
            
            # Calculate realized PnL
            pnl = (exit_price - position['entry_price']) * position['quantity']
            
            # Update capital and PnL tracking
            self.current_capital += pnl
            self.daily_pnl += pnl
            self.total_pnl += pnl
            
            # Update peak capital and drawdown
            if self.current_capital > self.peak_capital:
                self.peak_capital = self.current_capital
                self.current_drawdown = 0.0
            else:
                self.current_drawdown = (self.peak_capital - self.current_capital) / self.peak_capital
            
            # Create trade record
            trade_record = {
                **position,
                'exit_price': exit_price,
                'exit_time': datetime.now(),
                'realized_pnl': pnl,
                'pnl_percentage': (pnl / (position['entry_price'] * abs(position['quantity']))) * 100,
                'exit_reason': reason,
                'duration_minutes': (datetime.now() - position['entry_time']).total_seconds() / 60,
                'mae_percentage': (position['max_adverse_excursion'] / (position['entry_price'] * abs(position['quantity']))) * 100,
                'mfe_percentage': (position['max_favorable_excursion'] / (position['entry_price'] * abs(position['quantity']))) * 100
            }
            
            # Save trade to database
            data_manager.save_trade({
                'symbol': position['symbol'],
                'action': 'CLOSE',
                'quantity': position['quantity'],
                'price': exit_price,
                'order_type': 'MARKET',
                'pnl': pnl,
                'strategy': position['strategy']
            })
            
            # Remove from open positions
            del self.open_positions[position_id]
            
            logger.info(f"Position closed: {position['symbol']} - P&L: ₹{pnl:.2f}")
            
            return {
                'success': True,
                'trade_record': trade_record,
                'new_capital': self.current_capital,
                'total_pnl': self.total_pnl
            }
            
        except Exception as e:
            logger.error(f"Error closing position {position_id}: {e}")
            return {'success': False, 'reason': f'Close error: {e}'}
    
    def get_portfolio_metrics(self) -> Dict[str, Any]:
        """Get comprehensive portfolio performance metrics"""
        
        try:
            # Get recent trades
            trades_df = data_manager.get_trades(days=30)
            
            metrics = {
                'capital': {
                    'initial': self.initial_capital,
                    'current': self.current_capital,
                    'peak': self.peak_capital,
                    'total_return': ((self.current_capital - self.initial_capital) / self.initial_capital) * 100
                },
                'risk': {
                    'current_drawdown': self.current_drawdown * 100,
                    'max_drawdown': self.max_drawdown * 100,
                    'daily_pnl': self.daily_pnl,
                    'risk_per_trade': self.risk_per_trade * 100
                },
                'positions': {
                    'open_count': len(self.open_positions),
                    'max_positions': self.max_positions,
                    'daily_trades': self.daily_trades,
                    'max_daily_trades': self.max_daily_trades
                },
                'performance': {
                    'total_pnl': self.total_pnl,
                    'daily_pnl': self.daily_pnl,
                    'unrealized_pnl': sum(pos['unrealized_pnl'] for pos in self.open_positions.values())
                }
            }
            
            # Calculate trade statistics if we have trade data
            if not trades_df.empty and len(trades_df) > 0:
                winning_trades = trades_df[trades_df['pnl'] > 0]
                losing_trades = trades_df[trades_df['pnl'] < 0]
                
                metrics['trades'] = {
                    'total_trades': len(trades_df),
                    'winning_trades': len(winning_trades),
                    'losing_trades': len(losing_trades),
                    'win_rate': (len(winning_trades) / len(trades_df)) * 100 if len(trades_df) > 0 else 0,
                    'avg_win': winning_trades['pnl'].mean() if len(winning_trades) > 0 else 0,
                    'avg_loss': losing_trades['pnl'].mean() if len(losing_trades) > 0 else 0,
                    'largest_win': winning_trades['pnl'].max() if len(winning_trades) > 0 else 0,
                    'largest_loss': losing_trades['pnl'].min() if len(losing_trades) > 0 else 0,
                    'profit_factor': abs(winning_trades['pnl'].sum() / losing_trades['pnl'].sum()) if len(losing_trades) > 0 and losing_trades['pnl'].sum() != 0 else 0
                }
                
                # Calculate Sharpe ratio (simplified)
                if len(trades_df) > 1:
                    returns = trades_df['pnl'] / self.initial_capital
                    if returns.std() > 0:
                        metrics['performance']['sharpe_ratio'] = returns.mean() / returns.std() * np.sqrt(252)  # Annualized
                    else:
                        metrics['performance']['sharpe_ratio'] = 0
                else:
                    metrics['performance']['sharpe_ratio'] = 0
            else:
                metrics['trades'] = {
                    'total_trades': 0,
                    'winning_trades': 0,
                    'losing_trades': 0,
                    'win_rate': 0,
                    'avg_win': 0,
                    'avg_loss': 0,
                    'largest_win': 0,
                    'largest_loss': 0,
                    'profit_factor': 0
                }
                metrics['performance']['sharpe_ratio'] = 0
            
            return metrics
            
        except Exception as e:
            logger.error(f"Error calculating portfolio metrics: {e}")
            return {
                'capital': {'initial': self.initial_capital, 'current': self.current_capital},
                'error': str(e)
            }
    
    def should_stop_trading(self) -> Dict[str, Any]:
        """Check if trading should be stopped due to risk limits"""
        
        stop_reasons = []
        should_stop = False
        
        # Daily loss check
        daily_loss_pct = (self.daily_pnl / self.current_capital) * 100
        if daily_loss_pct <= -self.max_daily_loss * 100:
            stop_reasons.append(f"Daily loss limit reached: {daily_loss_pct:.1f}%")
            should_stop = True
        
        # Maximum drawdown check
        if self.current_drawdown >= self.max_drawdown:
            stop_reasons.append(f"Maximum drawdown reached: {self.current_drawdown*100:.1f}%")
            should_stop = True
        
        # Capital preservation check
        if self.current_capital <= self.initial_capital * 0.5:  # Lost 50% of capital
            stop_reasons.append("Critical capital loss: 50% of initial capital lost")
            should_stop = True
        
        # Daily trades limit
        if self.daily_trades >= self.max_daily_trades:
            stop_reasons.append(f"Daily trades limit reached: {self.daily_trades}")
            should_stop = True
        
        return {
            'should_stop': should_stop,
            'reasons': stop_reasons,
            'daily_loss_pct': daily_loss_pct,
            'current_drawdown_pct': self.current_drawdown * 100,
            'trades_taken': self.daily_trades
        }
    
    def calculate_kelly_criterion(self, win_rate: float, avg_win: float, avg_loss: float) -> float:
        """Calculate Kelly Criterion for optimal position sizing"""
        
        if avg_loss == 0 or win_rate <= 0 or win_rate >= 1:
            return 0.0
        
        try:
            # Kelly formula: f = (bp - q) / b
            # where b = avg_win/avg_loss, p = win_rate, q = 1 - win_rate
            b = abs(avg_win / avg_loss)
            p = win_rate
            q = 1 - win_rate
            
            kelly_fraction = (b * p - q) / b
            
            # Cap at 25% for safety
            return min(0.25, max(0.0, kelly_fraction))
            
        except Exception as e:
            logger.error(f"Error calculating Kelly criterion: {e}")
            return 0.0
    
    def update_position_sizing(self) -> None:
        """Update position sizing based on recent performance"""
        
        try:
            trades_df = data_manager.get_trades(days=30)
            
            if len(trades_df) >= 10:  # Need at least 10 trades for meaningful statistics
                winning_trades = trades_df[trades_df['pnl'] > 0]
                losing_trades = trades_df[trades_df['pnl'] < 0]
                
                if len(winning_trades) > 0 and len(losing_trades) > 0:
                    win_rate = len(winning_trades) / len(trades_df)
                    avg_win = winning_trades['pnl'].mean()
                    avg_loss = losing_trades['pnl'].mean()
                    
                    # Calculate Kelly criterion
                    kelly_fraction = self.calculate_kelly_criterion(win_rate, avg_win, avg_loss)
                    
                    # Adjust risk per trade based on Kelly criterion (conservative approach)
                    suggested_risk = kelly_fraction * 0.5  # Use half Kelly for safety
                    
                    # Update risk per trade with bounds
                    new_risk_per_trade = max(0.01, min(0.05, suggested_risk))  # Between 1% and 5%
                    
                    if abs(new_risk_per_trade - self.risk_per_trade) > 0.005:  # Only update if significant change
                        old_risk = self.risk_per_trade
                        self.risk_per_trade = new_risk_per_trade
                        
                        logger.info(f"Position sizing updated: {old_risk*100:.1f}% → {new_risk_per_trade*100:.1f}%")
            
        except Exception as e:
            logger.error(f"Error updating position sizing: {e}")
    
    def get_position_summary(self) -> List[Dict[str, Any]]:
        """Get summary of all open positions"""
        
        summary = []
        
        for position_id, position in self.open_positions.items():
            position_summary = {
                'position_id': position_id,
                'symbol': position['symbol'],
                'quantity': position['quantity'],
                'entry_price': position['entry_price'],
                'current_price': position['current_price'],
                'unrealized_pnl': position['unrealized_pnl'],
                'unrealized_pnl_pct': (position['unrealized_pnl'] / (position['entry_price'] * abs(position['quantity']))) * 100,
                'stop_loss': position['stop_loss'],
                'take_profit': position.get('take_profit'),
                'strategy': position['strategy'],
                'duration_hours': (datetime.now() - position['entry_time']).total_seconds() / 3600,
                'risk_amount': position['risk_amount']
            }
            
            summary.append(position_summary)
        
        # Sort by unrealized PnL
        summary.sort(key=lambda x: x['unrealized_pnl'], reverse=True)
        
        return summary
    
    def calculate_var(self, confidence_level: float = 0.05) -> float:
        """Calculate Value at Risk (VaR) based on historical trades"""
        
        try:
            trades_df = data_manager.get_trades(days=30)
            
            if len(trades_df) < 10:
                return 0.0
            
            # Calculate returns
            returns = trades_df['pnl'] / self.initial_capital
            
            # Calculate VaR
            var = np.percentile(returns, confidence_level * 100)
            
            # Convert to monetary value
            var_amount = var * self.current_capital
            
            return abs(var_amount)
            
        except Exception as e:
            logger.error(f"Error calculating VaR: {e}")
            return 0.0
    
    def reset_daily_metrics(self) -> None:
        """Reset daily metrics at market close or start of new day"""
        
        logger.info(f"Daily reset - P&L: ₹{self.daily_pnl:.2f}, Trades: {self.daily_trades}")
        
        # Save daily performance
        if self.daily_pnl != 0 or self.daily_trades > 0:
            try:
                # This would typically save to a performance tracking database
                daily_performance = {
                    'date': datetime.now().date(),
                    'pnl': self.daily_pnl,
                    'trades': self.daily_trades,
                    'capital': self.current_capital,
                    'drawdown': self.current_drawdown
                }
                
                logger.debug(f"Daily performance saved: {daily_performance}")
                
            except Exception as e:
                logger.error(f"Error saving daily performance: {e}")
        
        # Reset daily counters
        self.daily_pnl = 0.0
        self.daily_trades = 0
        
        # Update position sizing based on recent performance
        self.update_position_sizing()
        
        logger.info("Daily metrics reset completed")
    
    def get_risk_report(self) -> Dict[str, Any]:
        """Generate comprehensive risk report"""
        
        try:
            metrics = self.get_portfolio_metrics()
            var_5pct = self.calculate_var(0.05)
            
            # Calculate position concentration
            total_position_value = sum(
                abs(pos['quantity'] * pos['current_price']) 
                for pos in self.open_positions.values()
            )
            
            position_concentration = {}
            for pos in self.open_positions.values():
                symbol = pos['symbol']
                position_value = abs(pos['quantity'] * pos['current_price'])
                concentration_pct = (position_value / total_position_value) * 100 if total_position_value > 0 else 0
                
                if symbol in position_concentration:
                    position_concentration[symbol] += concentration_pct
                else:
                    position_concentration[symbol] = concentration_pct
            
            # Risk alerts
            risk_alerts = []
            
            if self.current_drawdown > 0.10:  # 10% drawdown warning
                risk_alerts.append(f"High drawdown: {self.current_drawdown*100:.1f}%")
            
            if len(self.open_positions) > self.max_positions * 0.8:  # 80% of max positions
                risk_alerts.append(f"High position count: {len(self.open_positions)}/{self.max_positions}")
            
            if any(conc > 30 for conc in position_concentration.values()):  # High concentration
                risk_alerts.append("High position concentration detected")
            
            if self.daily_pnl < -(self.current_capital * 0.03):  # 3% daily loss
                risk_alerts.append(f"High daily loss: ₹{self.daily_pnl:.2f}")
            
            report = {
                'timestamp': datetime.now(),
                'capital_metrics': metrics['capital'],
                'risk_metrics': {
                    'current_drawdown_pct': self.current_drawdown * 100,
                    'max_drawdown_pct': self.max_drawdown * 100,
                    'var_5pct': var_5pct,
                    'daily_loss_limit_pct': self.max_daily_loss * 100,
                    'risk_per_trade_pct': self.risk_per_trade * 100,
                    'position_utilization_pct': (len(self.open_positions) / self.max_positions) * 100
                },
                'position_metrics': {
                    'open_positions': len(self.open_positions),
                    'total_position_value': total_position_value,
                    'concentration': position_concentration,
                    'unrealized_pnl': sum(pos['unrealized_pnl'] for pos in self.open_positions.values())
                },
                'performance_metrics': metrics.get('trades', {}),
                'risk_alerts': risk_alerts,
                'stop_trading_check': self.should_stop_trading()
            }
            
            return report
            
        except Exception as e:
            logger.error(f"Error generating risk report: {e}")
            return {
                'timestamp': datetime.now(),
                'error': str(e),
                'basic_metrics': {
                    'capital': self.current_capital,
                    'positions': len(self.open_positions),
                    'daily_pnl': self.daily_pnl
                }
            }
    
    def set_capital(self, new_capital: float) -> None:
        """Update current capital (for paper trading adjustments)"""
        old_capital = self.current_capital
        self.current_capital = new_capital
        
        # Update peak capital if this is a new high
        if new_capital > self.peak_capital:
            self.peak_capital = new_capital
            self.current_drawdown = 0.0
        else:
            self.current_drawdown = (self.peak_capital - new_capital) / self.peak_capital
        
        logger.info(f"Capital updated: ₹{old_capital:,.2f} → ₹{new_capital:,.2f}")
    
    def emergency_close_all_positions(self, reason: str = "Emergency stop") -> List[Dict[str, Any]]:
        """Emergency close all open positions"""
        
        logger.warning(f"EMERGENCY: Closing all positions - {reason}")
        
        closed_positions = []
        
        for position_id in list(self.open_positions.keys()):
            try:
                position = self.open_positions[position_id]
                # Use current price as exit price for emergency close
                exit_price = position['current_price']
                
                result = self.close_position(position_id, exit_price, f"Emergency: {reason}")
                
                if result['success']:
                    closed_positions.append(result['trade_record'])
                
            except Exception as e:
                logger.error(f"Error emergency closing position {position_id}: {e}")
                continue
        
        logger.warning(f"Emergency close completed: {len(closed_positions)} positions closed")
        
        return closed_positions
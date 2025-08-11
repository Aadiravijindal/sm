#!/usr/bin/env python3
"""
Zerodha Kite API Integration for Trading Bot
"""

import os
import json
import pandas as pd
import numpy as np
from datetime import datetime, timedelta
from typing import Dict, List, Optional, Any, Union
from kiteconnect import KiteConnect, KiteTicker
import threading
import time
import logging
from utils import logger, config_manager, data_manager

class ZerodhaAPI:
    """Zerodha Kite API wrapper with paper trading simulation"""
    
    def __init__(self, paper_mode: bool = True):
        self.paper_mode = paper_mode
        self.kite = None
        self.ticker = None
        self.positions = {}
        self.orders = {}
        self.balance = 0.0
        
        # Paper trading simulation
        self.paper_balance = 100000.0  # Default paper trading balance
        self.paper_positions = {}
        self.paper_orders = {}
        self.order_id_counter = 1000
        
        if not paper_mode:
            self._initialize_kite_api()
        
        logger.info(f"Zerodha API initialized - Mode: {'PAPER' if paper_mode else 'LIVE'}")
    
    def _initialize_kite_api(self):
        """Initialize Kite API connection"""
        try:
            api_key = config_manager.get('kite_api_key')
            api_secret = config_manager.get('kite_api_secret')
            access_token = config_manager.get('kite_access_token')
            
            if not all([api_key, api_secret, access_token]):
                logger.error("Missing Kite API credentials")
                return False
            
            self.kite = KiteConnect(api_key=api_key)
            self.kite.set_access_token(access_token)
            
            # Test connection
            profile = self.kite.profile()
            logger.info(f"Connected to Kite API - User: {profile.get('user_name', 'Unknown')}")
            
            # Initialize ticker for real-time data
            self.ticker = KiteTicker(api_key, access_token)
            self._setup_ticker_callbacks()
            
            return True
            
        except Exception as e:
            logger.error(f"Failed to initialize Kite API: {e}")
            return False
    
    def _setup_ticker_callbacks(self):
        """Setup ticker callbacks for real-time data"""
        if not self.ticker:
            return
        
        def on_ticks(ws, ticks):
            """Handle incoming tick data"""
            try:
                for tick in ticks:
                    # Process real-time tick data
                    symbol = tick.get('instrument_token')
                    price = tick.get('last_price', 0)
                    
                    # Update positions with current prices
                    self._update_positions_with_tick(symbol, price)
                    
            except Exception as e:
                logger.error(f"Error processing tick data: {e}")
        
        def on_connect(ws, response):
            logger.info("Ticker connected successfully")
        
        def on_error(ws, code, reason):
            logger.error(f"Ticker error: {code} - {reason}")
        
        def on_close(ws, code, reason):
            logger.info(f"Ticker connection closed: {code} - {reason}")
        
        self.ticker.on_ticks = on_ticks
        self.ticker.on_connect = on_connect
        self.ticker.on_error = on_error
        self.ticker.on_close = on_close
    
    def _update_positions_with_tick(self, instrument_token: str, price: float):
        """Update position values with real-time tick data"""
        try:
            # This would update position values in real-time
            # Implementation depends on position tracking requirements
            pass
        except Exception as e:
            logger.error(f"Error updating positions with tick: {e}")
    
    def get_instruments(self, exchange: str = "NSE") -> pd.DataFrame:
        """Get instrument list"""
        try:
            if self.paper_mode:
                # Return mock instruments for paper trading
                return self._get_mock_instruments()
            
            instruments = self.kite.instruments(exchange)
            return pd.DataFrame(instruments)
            
        except Exception as e:
            logger.error(f"Error fetching instruments: {e}")
            return pd.DataFrame()
    
    def _get_mock_instruments(self) -> pd.DataFrame:
        """Get mock instruments for paper trading"""
        from utils import get_nse_symbols
        symbols = get_nse_symbols()
        
        instruments = []
        for i, symbol in enumerate(symbols, start=1):
            instruments.append({
                'instrument_token': f"NSE:{symbol}",
                'exchange_token': i,
                'tradingsymbol': symbol,
                'name': symbol,
                'last_price': 0,
                'expiry': '',
                'strike': 0,
                'tick_size': 0.05,
                'lot_size': 1,
                'instrument_type': 'EQ',
                'segment': 'NSE',
                'exchange': 'NSE'
            })
        
        return pd.DataFrame(instruments)
    
    def get_quote(self, symbol: str) -> Dict[str, Any]:
        """Get live quote for symbol"""
        try:
            if self.paper_mode:
                return self._get_mock_quote(symbol)
            
            instrument_key = f"NSE:{symbol}"
            quote = self.kite.quote(instrument_key)
            
            if instrument_key in quote:
                data = quote[instrument_key]
                return {
                    'symbol': symbol,
                    'last_price': data.get('last_price', 0),
                    'open': data.get('ohlc', {}).get('open', 0),
                    'high': data.get('ohlc', {}).get('high', 0),
                    'low': data.get('ohlc', {}).get('low', 0),
                    'close': data.get('ohlc', {}).get('close', 0),
                    'volume': data.get('volume', 0),
                    'change': data.get('net_change', 0),
                    'timestamp': datetime.now()
                }
            
            return {}
            
        except Exception as e:
            logger.error(f"Error fetching quote for {symbol}: {e}")
            return self._get_mock_quote(symbol)
    
    def _get_mock_quote(self, symbol: str) -> Dict[str, Any]:
        """Generate mock quote for paper trading"""
        # Generate realistic mock price data
        import random
        base_price = random.uniform(100, 2000)
        change_pct = random.uniform(-5, 5)
        
        return {
            'symbol': symbol,
            'last_price': round(base_price * (1 + change_pct/100), 2),
            'open': round(base_price, 2),
            'high': round(base_price * 1.03, 2),
            'low': round(base_price * 0.97, 2),
            'close': round(base_price, 2),
            'volume': random.randint(10000, 1000000),
            'change': round(base_price * change_pct/100, 2),
            'timestamp': datetime.now()
        }
    
    def place_order(self, symbol: str, action: str, quantity: int, 
                   order_type: str = "MARKET", price: float = 0.0,
                   stop_loss: float = 0.0, take_profit: float = 0.0) -> Dict[str, Any]:
        """Place trading order"""
        try:
            if self.paper_mode:
                return self._place_paper_order(symbol, action, quantity, order_type, price, stop_loss, take_profit)
            
            # Live trading order placement
            transaction_type = "BUY" if action.upper() == "BUY" else "SELL"
            
            order_params = {
                'tradingsymbol': symbol,
                'exchange': 'NSE',
                'transaction_type': transaction_type,
                'quantity': quantity,
                'order_type': order_type,
                'product': 'MIS',  # Intraday
                'validity': 'DAY'
            }
            
            if order_type == "LIMIT" and price > 0:
                order_params['price'] = price
            
            order_id = self.kite.place_order(**order_params)
            
            # Place SL and TP orders if specified
            if stop_loss > 0:
                self._place_stop_loss_order(symbol, quantity, stop_loss, transaction_type)
            
            if take_profit > 0:
                self._place_take_profit_order(symbol, quantity, take_profit, transaction_type)
            
            return {
                'status': 'COMPLETE',
                'order_id': order_id,
                'message': f'Order placed successfully'
            }
            
        except Exception as e:
            logger.error(f"Error placing order: {e}")
            return {
                'status': 'REJECTED',
                'order_id': None,
                'message': str(e)
            }
    
    def _place_paper_order(self, symbol: str, action: str, quantity: int,
                          order_type: str, price: float, stop_loss: float, take_profit: float) -> Dict[str, Any]:
        """Simulate paper trading order"""
        try:
            order_id = f"PAPER_{self.order_id_counter}"
            self.order_id_counter += 1
            
            # Get current price
            quote = self.get_quote(symbol)
            current_price = quote.get('last_price', price if price > 0 else 100.0)
            
            # Calculate order value
            order_value = current_price * quantity
            
            # Check if sufficient balance
            if action.upper() == "BUY" and order_value > self.paper_balance:
                return {
                    'status': 'REJECTED',
                    'order_id': None,
                    'message': 'Insufficient balance'
                }
            
            # Execute paper order
            if action.upper() == "BUY":
                self.paper_balance -= order_value
                if symbol in self.paper_positions:
                    # Average price calculation for additional buy
                    existing_qty = self.paper_positions[symbol]['quantity']
                    existing_price = self.paper_positions[symbol]['average_price']
                    
                    total_qty = existing_qty + quantity
                    avg_price = ((existing_price * existing_qty) + (current_price * quantity)) / total_qty
                    
                    self.paper_positions[symbol]['quantity'] = total_qty
                    self.paper_positions[symbol]['average_price'] = avg_price
                else:
                    self.paper_positions[symbol] = {
                        'quantity': quantity,
                        'average_price': current_price,
                        'current_price': current_price,
                        'pnl': 0.0
                    }
            
            else:  # SELL
                if symbol in self.paper_positions and self.paper_positions[symbol]['quantity'] >= quantity:
                    self.paper_balance += order_value
                    self.paper_positions[symbol]['quantity'] -= quantity
                    
                    if self.paper_positions[symbol]['quantity'] == 0:
                        del self.paper_positions[symbol]
                else:
                    return {
                        'status': 'REJECTED',
                        'order_id': None,
                        'message': 'Insufficient quantity to sell'
                    }
            
            # Save order record
            order_record = {
                'order_id': order_id,
                'symbol': symbol,
                'action': action,
                'quantity': quantity,
                'price': current_price,
                'timestamp': datetime.now(),
                'status': 'COMPLETE'
            }
            
            self.paper_orders[order_id] = order_record
            
            # Save to database
            data_manager.save_trade({
                'symbol': symbol,
                'action': action,
                'quantity': quantity,
                'price': current_price,
                'order_type': order_type,
                'mode': 'paper'
            })
            
            logger.info(f"Paper order executed: {action} {quantity} {symbol} @ ₹{current_price:.2f}")
            
            return {
                'status': 'COMPLETE',
                'order_id': order_id,
                'message': 'Paper order executed successfully',
                'execution_price': current_price
            }
            
        except Exception as e:
            logger.error(f"Error executing paper order: {e}")
            return {
                'status': 'REJECTED',
                'order_id': None,
                'message': str(e)
            }
    
    def _place_stop_loss_order(self, symbol: str, quantity: int, stop_loss: float, original_transaction_type: str):
        """Place stop loss order"""
        try:
            sl_transaction_type = "SELL" if original_transaction_type == "BUY" else "BUY"
            
            sl_params = {
                'tradingsymbol': symbol,
                'exchange': 'NSE',
                'transaction_type': sl_transaction_type,
                'quantity': quantity,
                'order_type': 'SL',
                'product': 'MIS',
                'validity': 'DAY',
                'trigger_price': stop_loss,
                'price': stop_loss
            }
            
            if not self.paper_mode:
                sl_order_id = self.kite.place_order(**sl_params)
                logger.info(f"Stop loss order placed: {sl_order_id}")
            else:
                logger.info(f"Paper stop loss set at ₹{stop_loss:.2f}")
                
        except Exception as e:
            logger.error(f"Error placing stop loss order: {e}")
    
    def _place_take_profit_order(self, symbol: str, quantity: int, take_profit: float, original_transaction_type: str):
        """Place take profit order"""
        try:
            tp_transaction_type = "SELL" if original_transaction_type == "BUY" else "BUY"
            
            tp_params = {
                'tradingsymbol': symbol,
                'exchange': 'NSE',
                'transaction_type': tp_transaction_type,
                'quantity': quantity,
                'order_type': 'LIMIT',
                'product': 'MIS',
                'validity': 'DAY',
                'price': take_profit
            }
            
            if not self.paper_mode:
                tp_order_id = self.kite.place_order(**tp_params)
                logger.info(f"Take profit order placed: {tp_order_id}")
            else:
                logger.info(f"Paper take profit set at ₹{take_profit:.2f}")
                
        except Exception as e:
            logger.error(f"Error placing take profit order: {e}")
    
    def get_positions(self) -> List[Dict[str, Any]]:
        """Get current positions"""
        try:
            if self.paper_mode:
                return self._get_paper_positions()
            
            positions = self.kite.positions()
            return positions.get('net', [])
            
        except Exception as e:
            logger.error(f"Error fetching positions: {e}")
            return []
    
    def _get_paper_positions(self) -> List[Dict[str, Any]]:
        """Get paper trading positions"""
        positions = []
        
        for symbol, position_data in self.paper_positions.items():
            # Update current price
            quote = self.get_quote(symbol)
            current_price = quote.get('last_price', position_data['average_price'])
            
            # Calculate PnL
            pnl = (current_price - position_data['average_price']) * position_data['quantity']
            
            positions.append({
                'tradingsymbol': symbol,
                'quantity': position_data['quantity'],
                'average_price': position_data['average_price'],
                'last_price': current_price,
                'pnl': pnl,
                'product': 'MIS'
            })
            
            # Update stored position data
            self.paper_positions[symbol]['current_price'] = current_price
            self.paper_positions[symbol]['pnl'] = pnl
        
        return positions
    
    def get_orders(self) -> List[Dict[str, Any]]:
        """Get order history"""
        try:
            if self.paper_mode:
                return list(self.paper_orders.values())
            
            orders = self.kite.orders()
            return orders
            
        except Exception as e:
            logger.error(f"Error fetching orders: {e}")
            return []
    
    def cancel_order(self, order_id: str) -> Dict[str, Any]:
        """Cancel pending order"""
        try:
            if self.paper_mode:
                if order_id in self.paper_orders:
                    self.paper_orders[order_id]['status'] = 'CANCELLED'
                    return {'status': 'SUCCESS', 'message': 'Paper order cancelled'}
                return {'status': 'ERROR', 'message': 'Order not found'}
            
            result = self.kite.cancel_order(order_id=order_id)
            return {'status': 'SUCCESS', 'message': 'Order cancelled successfully'}
            
        except Exception as e:
            logger.error(f"Error cancelling order: {e}")
            return {'status': 'ERROR', 'message': str(e)}
    
    def close_position(self, symbol: str, quantity: int = None) -> Dict[str, Any]:
        """Close position (market order)"""
        try:
            # Get current position
            positions = self.get_positions()
            position = None
            
            for pos in positions:
                if pos.get('tradingsymbol') == symbol:
                    position = pos
                    break
            
            if not position:
                return {'status': 'ERROR', 'message': 'Position not found'}
            
            current_quantity = position.get('quantity', 0)
            if current_quantity == 0:
                return {'status': 'ERROR', 'message': 'No quantity to close'}
            
            # Determine close quantity
            close_quantity = quantity if quantity else abs(current_quantity)
            
            # Determine action (opposite of current position)
            action = "SELL" if current_quantity > 0 else "BUY"
            
            # Place market order to close
            result = self.place_order(
                symbol=symbol,
                action=action,
                quantity=close_quantity,
                order_type="MARKET"
            )
            
            return result
            
        except Exception as e:
            logger.error(f"Error closing position: {e}")
            return {'status': 'ERROR', 'message': str(e)}
    
    def get_margins(self) -> Dict[str, Any]:
        """Get account margins"""
        try:
            if self.paper_mode:
                return {
                    'equity': {
                        'available': {
                            'cash': self.paper_balance,
                            'intraday_payin': self.paper_balance
                        },
                        'utilised': {
                            'debits': sum(pos['quantity'] * pos['average_price'] 
                                        for pos in self.paper_positions.values())
                        }
                    }
                }
            
            margins = self.kite.margins()
            return margins
            
        except Exception as e:
            logger.error(f"Error fetching margins: {e}")
            return {'equity': {'available': {'cash': 0}}}
    
    def set_paper_balance(self, amount: float):
        """Set paper trading balance"""
        self.paper_balance = amount
        logger.info(f"Paper trading balance set to ₹{amount:,.2f}")
    
    def get_paper_balance(self) -> float:
        """Get current paper trading balance"""
        return self.paper_balance
    
    def reset_paper_account(self):
        """Reset paper trading account"""
        self.paper_balance = 100000.0
        self.paper_positions.clear()
        self.paper_orders.clear()
        self.order_id_counter = 1000
        logger.info("Paper trading account reset")
    
    def get_historical_data(self, symbol: str, from_date: datetime, to_date: datetime, interval: str = "day") -> pd.DataFrame:
        """Get historical data"""
        try:
            if self.paper_mode:
                # Return mock historical data for paper trading
                return self._generate_mock_historical_data(symbol, from_date, to_date, interval)
            
            instrument_token = self._get_instrument_token(symbol)
            if not instrument_token:
                return pd.DataFrame()
            
            historical_data = self.kite.historical_data(
                instrument_token=instrument_token,
                from_date=from_date,
                to_date=to_date,
                interval=interval
            )
            
            return pd.DataFrame(historical_data)
            
        except Exception as e:
            logger.error(f"Error fetching historical data: {e}")
            return pd.DataFrame()
    
    def _get_instrument_token(self, symbol: str) -> Optional[str]:
        """Get instrument token for symbol"""
        try:
            instruments = self.get_instruments()
            if instruments.empty:
                return None
            
            filtered = instruments[instruments['tradingsymbol'] == symbol]
            if filtered.empty:
                return None
            
            return filtered.iloc[0]['instrument_token']
            
        except Exception as e:
            logger.error(f"Error getting instrument token: {e}")
            return None
    
    def _generate_mock_historical_data(self, symbol: str, from_date: datetime, to_date: datetime, interval: str) -> pd.DataFrame:
        """Generate mock historical data for paper trading"""
        try:
            import random
            
            # Calculate number of data points based on interval
            if interval == "minute":
                delta = timedelta(minutes=1)
            elif interval == "5minute":
                delta = timedelta(minutes=5)
            elif interval == "hour":
                delta = timedelta(hours=1)
            else:  # day
                delta = timedelta(days=1)
            
            dates = []
            current_date = from_date
            while current_date <= to_date:
                dates.append(current_date)
                current_date += delta
            
            # Generate realistic price data
            base_price = random.uniform(100, 1000)
            data = []
            
            for i, date in enumerate(dates):
                # Add some random walk to price
                price_change = random.uniform(-0.05, 0.05)  # ±5% change
                base_price *= (1 + price_change)
                
                open_price = base_price
                high_price = base_price * random.uniform(1.0, 1.03)
                low_price = base_price * random.uniform(0.97, 1.0)
                close_price = base_price * random.uniform(0.98, 1.02)
                volume = random.randint(10000, 1000000)
                
                data.append({
                    'date': date,
                    'open': round(open_price, 2),
                    'high': round(high_price, 2),
                    'low': round(low_price, 2),
                    'close': round(close_price, 2),
                    'volume': volume
                })
                
                base_price = close_price
            
            return pd.DataFrame(data)
            
        except Exception as e:
            logger.error(f"Error generating mock historical data: {e}")
            return pd.DataFrame()
    
    def start_ticker(self, tokens: List[str]):
        """Start real-time ticker"""
        try:
            if self.paper_mode:
                logger.info("Paper mode - ticker simulation started")
                return
            
            if not self.ticker:
                logger.error("Ticker not initialized")
                return
            
            # Convert symbols to instrument tokens
            instrument_tokens = []
            for token in tokens:
                inst_token = self._get_instrument_token(token)
                if inst_token:
                    instrument_tokens.append(inst_token)
            
            if instrument_tokens:
                self.ticker.subscribe(instrument_tokens)
                self.ticker.set_mode(self.ticker.MODE_LTP, instrument_tokens)  # LTP mode
                
                # Start ticker in separate thread
                ticker_thread = threading.Thread(target=self.ticker.connect)
                ticker_thread.daemon = True
                ticker_thread.start()
                
                logger.info(f"Ticker started for {len(instrument_tokens)} instruments")
        
        except Exception as e:
            logger.error(f"Error starting ticker: {e}")
    
    def stop_ticker(self):
        """Stop real-time ticker"""
        try:
            if self.ticker and not self.paper_mode:
                self.ticker.close()
                logger.info("Ticker stopped")
        except Exception as e:
            logger.error(f"Error stopping ticker: {e}")
    
    def is_connected(self) -> bool:
        """Check if API is connected"""
        try:
            if self.paper_mode:
                return True
            
            if not self.kite:
                return False
            
            # Test connection with a simple API call
            profile = self.kite.profile()
            return profile is not None
            
        except Exception as e:
            logger.error(f"Connection check failed: {e}")
            return False
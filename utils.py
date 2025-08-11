import os
import logging
import json
import pandas as pd
from datetime import datetime, timedelta
from typing import Dict, List, Any, Optional
import sqlite3
from dotenv import load_dotenv
from rich.console import Console
from rich.table import Table
from rich.live import Live
from rich.panel import Panel
import time

# Load environment variables
load_dotenv()

console = Console()

class Logger:
    """Centralized logging system"""
    
    def __init__(self, name: str = "trading_bot"):
        self.logger = logging.getLogger(name)
        self.setup_logging()
    
    def setup_logging(self):
        """Setup logging configuration"""
        if not os.path.exists("logs"):
            os.makedirs("logs")
        
        # Create formatters
        file_formatter = logging.Formatter(
            '%(asctime)s - %(name)s - %(levelname)s - %(message)s'
        )
        console_formatter = logging.Formatter(
            '%(levelname)s - %(message)s'
        )
        
        # File handler
        file_handler = logging.FileHandler(
            f"logs/trading_{datetime.now().strftime('%Y%m%d')}.log"
        )
        file_handler.setFormatter(file_formatter)
        file_handler.setLevel(logging.DEBUG)
        
        # Console handler
        console_handler = logging.StreamHandler()
        console_handler.setFormatter(console_formatter)
        console_handler.setLevel(logging.INFO)
        
        # Configure logger
        self.logger.setLevel(logging.DEBUG)
        self.logger.addHandler(file_handler)
        self.logger.addHandler(console_handler)
    
    def info(self, message: str):
        self.logger.info(message)
    
    def warning(self, message: str):
        self.logger.warning(message)
    
    def error(self, message: str):
        self.logger.error(message)
    
    def debug(self, message: str):
        self.logger.debug(message)

class DataManager:
    """Data storage and retrieval system"""
    
    def __init__(self, db_path: str = "trading_data.db"):
        self.db_path = db_path
        self.init_database()
        self.logger = Logger("DataManager")
    
    def init_database(self):
        """Initialize SQLite database"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        # Create tables
        cursor.execute('''
        CREATE TABLE IF NOT EXISTS trades (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp TEXT,
            symbol TEXT,
            action TEXT,
            quantity INTEGER,
            price REAL,
            order_type TEXT,
            pnl REAL,
            strategy TEXT,
            mode TEXT
        )
        ''')
        
        cursor.execute('''
        CREATE TABLE IF NOT EXISTS portfolio (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp TEXT,
            symbol TEXT,
            quantity INTEGER,
            avg_price REAL,
            current_price REAL,
            pnl REAL,
            mode TEXT
        )
        ''')
        
        cursor.execute('''
        CREATE TABLE IF NOT EXISTS performance (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT,
            total_pnl REAL,
            winning_trades INTEGER,
            losing_trades INTEGER,
            total_trades INTEGER,
            max_drawdown REAL,
            mode TEXT
        )
        ''')
        
        conn.commit()
        conn.close()
    
    def save_trade(self, trade_data: Dict[str, Any]):
        """Save trade to database"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        cursor.execute('''
        INSERT INTO trades (timestamp, symbol, action, quantity, price, order_type, pnl, strategy, mode)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''', (
            datetime.now().isoformat(),
            trade_data['symbol'],
            trade_data['action'],
            trade_data['quantity'],
            trade_data['price'],
            trade_data['order_type'],
            trade_data.get('pnl', 0),
            trade_data.get('strategy', 'unknown'),
            trade_data.get('mode', 'paper')
        ))
        
        conn.commit()
        conn.close()
        self.logger.info(f"Trade saved: {trade_data['action']} {trade_data['quantity']} {trade_data['symbol']} @ {trade_data['price']}")
    
    def get_trades(self, days: int = 30, mode: str = "paper") -> pd.DataFrame:
        """Get recent trades"""
        conn = sqlite3.connect(self.db_path)
        
        query = '''
        SELECT * FROM trades 
        WHERE timestamp >= ? AND mode = ?
        ORDER BY timestamp DESC
        '''
        
        start_date = (datetime.now() - timedelta(days=days)).isoformat()
        df = pd.read_sql_query(query, conn, params=[start_date, mode])
        conn.close()
        
        return df
    
    def update_portfolio(self, symbol: str, quantity: int, avg_price: float, current_price: float, mode: str = "paper"):
        """Update portfolio position"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        pnl = (current_price - avg_price) * quantity
        
        # Check if position exists
        cursor.execute('SELECT id FROM portfolio WHERE symbol = ? AND mode = ?', (symbol, mode))
        existing = cursor.fetchone()
        
        if existing:
            cursor.execute('''
            UPDATE portfolio 
            SET quantity = ?, avg_price = ?, current_price = ?, pnl = ?, timestamp = ?
            WHERE symbol = ? AND mode = ?
            ''', (quantity, avg_price, current_price, pnl, datetime.now().isoformat(), symbol, mode))
        else:
            cursor.execute('''
            INSERT INTO portfolio (timestamp, symbol, quantity, avg_price, current_price, pnl, mode)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ''', (datetime.now().isoformat(), symbol, quantity, avg_price, current_price, pnl, mode))
        
        conn.commit()
        conn.close()

class ConfigManager:
    """Configuration management"""
    
    def __init__(self):
        self.config = self.load_config()
        self.logger = Logger("ConfigManager")
    
    def load_config(self) -> Dict[str, Any]:
        """Load configuration from environment"""
        return {
            'kite_api_key': os.getenv('KITE_API_KEY', 'xrdvu6vv4np6qp6s'),
            'kite_api_secret': os.getenv('KITE_API_SECRET', 'u5degjmqzpxtwj97bifq8js9i9xpz3vu'),
            'kite_access_token': os.getenv('KITE_ACCESS_TOKEN', '9DXM9XotKh1ywQgVXWAbaHe59obI76Ta'),
            'kite_request_token': os.getenv('KITE_REQUEST_TOKEN', '2X6JnkoUcXNdtd16wXXQqRvhqVvGmt9S'),
            'twitter_bearer_token': os.getenv('TWITTER_BEARER_TOKEN', ''),
            'max_positions': int(os.getenv('MAX_POSITIONS', '10')),
            'risk_per_trade': float(os.getenv('RISK_PER_TRADE', '0.02')),
            'max_daily_loss': float(os.getenv('MAX_DAILY_LOSS', '0.05')),
            'trading_start_time': os.getenv('TRADING_START_TIME', '09:15'),
            'trading_end_time': os.getenv('TRADING_END_TIME', '15:30'),
        }
    
    def get(self, key: str, default: Any = None) -> Any:
        """Get configuration value"""
        return self.config.get(key, default)
    
    def validate_credentials(self) -> bool:
        """Validate API credentials"""
        required_keys = ['kite_api_key', 'kite_api_secret', 'kite_access_token']
        
        for key in required_keys:
            if not self.config.get(key):
                self.logger.error(f"Missing required credential: {key}")
                return False
        
        return True

class DisplayManager:
    """Real-time display and dashboard"""
    
    def __init__(self):
        self.console = Console()
        self.logger = Logger("DisplayManager")
    
    def create_dashboard_table(self, portfolio_data: List[Dict], performance: Dict) -> Table:
        """Create dashboard table"""
        table = Table(title="Trading Bot Dashboard")
        
        table.add_column("Symbol", style="cyan")
        table.add_column("Quantity", justify="right", style="green")
        table.add_column("Avg Price", justify="right", style="yellow")
        table.add_column("Current Price", justify="right", style="yellow")
        table.add_column("P&L", justify="right", style="red")
        table.add_column("P&L %", justify="right", style="red")
        
        total_pnl = 0
        for position in portfolio_data:
            pnl_pct = ((position['current_price'] - position['avg_price']) / position['avg_price']) * 100
            pnl_color = "green" if position['pnl'] >= 0 else "red"
            
            table.add_row(
                position['symbol'],
                str(position['quantity']),
                f"₹{position['avg_price']:.2f}",
                f"₹{position['current_price']:.2f}",
                f"[{pnl_color}]₹{position['pnl']:.2f}[/{pnl_color}]",
                f"[{pnl_color}]{pnl_pct:.2f}%[/{pnl_color}]"
            )
            total_pnl += position['pnl']
        
        # Add summary row
        table.add_row("", "", "", "TOTAL", f"₹{total_pnl:.2f}", "", style="bold")
        
        return table
    
    def show_performance_panel(self, performance: Dict) -> Panel:
        """Show performance statistics"""
        content = f"""
📊 Performance Summary
Total P&L: ₹{performance.get('total_pnl', 0):.2f}
Win Rate: {performance.get('win_rate', 0):.1f}%
Total Trades: {performance.get('total_trades', 0)}
Max Drawdown: {performance.get('max_drawdown', 0):.2f}%
        """.strip()
        
        return Panel(content, title="Performance", border_style="blue")
    
    def display_trade_alert(self, trade_data: Dict):
        """Display trade alert"""
        action_color = "green" if trade_data['action'] == 'BUY' else "red"
        
        self.console.print(
            f"🔔 [{action_color}]{trade_data['action']}[/{action_color}] "
            f"{trade_data['quantity']} {trade_data['symbol']} @ ₹{trade_data['price']:.2f}"
        )

def retry_on_failure(max_retries: int = 3, delay: float = 1.0):
    """Decorator for retry logic"""
    def decorator(func):
        def wrapper(*args, **kwargs):
            last_exception = None
            
            for attempt in range(max_retries):
                try:
                    return func(*args, **kwargs)
                except Exception as e:
                    last_exception = e
                    if attempt < max_retries - 1:
                        time.sleep(delay * (2 ** attempt))  # Exponential backoff
                    else:
                        logging.error(f"Function {func.__name__} failed after {max_retries} attempts: {e}")
            
            raise last_exception
        
        return wrapper
    return decorator

def is_market_open() -> bool:
    """Check if market is open"""
    now = datetime.now()
    
    # Check if it's a weekday
    if now.weekday() >= 5:  # Saturday = 5, Sunday = 6
        return False
    
    # Check trading hours (9:15 AM to 3:30 PM)
    market_start = now.replace(hour=9, minute=15, second=0, microsecond=0)
    market_end = now.replace(hour=15, minute=30, second=0, microsecond=0)
    
    return market_start <= now <= market_end

def calculate_position_size(capital: float, risk_per_trade: float, entry_price: float, stop_loss: float) -> int:
    """Calculate position size based on risk management"""
    risk_amount = capital * risk_per_trade
    risk_per_share = abs(entry_price - stop_loss)
    
    if risk_per_share == 0:
        return 0
    
    position_size = int(risk_amount / risk_per_share)
    return max(1, position_size)

def format_currency(amount: float) -> str:
    """Format currency for Indian rupees"""
    return f"₹{amount:,.2f}"

def get_nse_symbols() -> List[str]:
    """Get list of popular NSE symbols"""
    return [
        "RELIANCE", "TCS", "HDFCBANK", "INFY", "HINDUNILVR", "HDFC", "ICICIBANK",
        "KOTAKBANK", "BHARTIARTL", "ITC", "SBIN", "BAJFINANCE", "ASIANPAINT",
        "MARUTI", "AXISBANK", "LT", "DMART", "SUNPHARMA", "TITAN", "ULTRACEMCO",
        "WIPRO", "NESTLEIND", "POWERGRID", "NTPC", "COALINDIA", "HCLTECH",
        "BAJAJFINSV", "DRREDDY", "JSWSTEEL", "GRASIM", "ADANIPORTS", "TATASTEEL",
        "CIPLA", "TECHM", "INDUSINDBK", "BPCL", "EICHERMOT", "HEROMOTOCO",
        "BRITANNIA", "SHREECEM", "UPL", "DIVISLAB", "HINDALCO", "TATAMOTORS"
    ]

# Global instances
logger = Logger()
config_manager = ConfigManager()
data_manager = DataManager()
display_manager = DisplayManager()
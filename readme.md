# 🚀 AI-Powered Trading Bot for Indian Stock Markets

A production-grade, fully functional AI-powered trading bot for NSE and BSE with real-time analysis, multiple strategies, and comprehensive risk management.

## ✨ Features

### 📊 Market Coverage & Data
- **Real-time data** from NSE/BSE via Yahoo Finance
- **Technical Analysis**: RSI, MACD, EMA, SMA, Bollinger Bands, VWAP, ATR, Fibonacci
- **Multi-timeframe analysis**: 1min, 5min, 15min, 1hour, daily
- **Fundamental Analysis**: P/E ratio, EPS, ROE, debt-to-equity, balance sheet metrics
- **Sentiment Analysis**: News scraping from major financial portals
- **Event-driven strategies**: RBI announcements, budget sessions, earnings

### 🎯 Trading Strategies
- **Intraday Trading**: Mean reversion and momentum strategies
- **Swing Trading**: Multi-day trend-following strategies
- **Scalping**: High-frequency quick profit strategies  
- **ML Strategy**: XGBoost-based machine learning predictions
- **Modular architecture**: Easy to add new strategies

### 🛡️ Risk Management
- **Position sizing** based on Kelly criterion and fixed-fractional models
- **Dynamic stop-loss**: ATR-based and percentage-based
- **Risk per trade**: Configurable percentage of capital (1-5%)
- **Daily loss limits**: Maximum drawdown protection
- **Portfolio limits**: Maximum positions and concentration limits

### 🔄 Execution Modes
- **Paper Trading**: Risk-free testing with virtual money
- **Live Trading**: Real money trading via Zerodha Kite API
- **Real-time dashboard**: Live portfolio tracking and performance metrics

## 📋 Requirements

### System Requirements
- **Python 3.9+** (Required for all financial libraries)
- **Minimum RAM**: 4GB (8GB recommended)
- **Storage**: 2GB free space
- **Internet**: Stable connection for real-time data

### API Requirements
- **Zerodha Kite API**: For live trading (optional for paper trading)
- **Yahoo Finance**: Automatic (no API key needed)

## 🛠️ Installation

### Step 1: Install Python 3.9

#### Ubuntu/Debian
```bash
sudo apt update
sudo apt install python3.9 python3.9-pip python3.9-venv python3.9-dev
```

#### CentOS/RHEL
```bash
sudo yum install python39 python39-pip python39-devel
```

#### Windows
1. Download Python 3.9 from [python.org](https://www.python.org/downloads/)
2. Run installer and check "Add Python to PATH"

#### macOS
```bash
brew install python@3.9
```

### Step 2: Clone and Setup
```bash
# Clone the repository (if you have it) or create directory
mkdir trading_bot
cd trading_bot

# Copy all the provided files to this directory
# main.py, trading_engine.py, market_data.py, broker_api.py, risk_manager.py, utils.py, requirements.txt, .env.example

# Create virtual environment
python3.9 -m venv trading_env

# Activate virtual environment
source trading_env/bin/activate  # Linux/Mac
# trading_env\Scripts\activate   # Windows

# Upgrade pip
pip install --upgrade pip

# Install dependencies
pip install -r requirements.txt
```

### Step 3: Install TA-Lib (Required for Technical Analysis)

#### Ubuntu/Debian
```bash
sudo apt-get install build-essential
wget http://prdownloads.sourceforge.net/ta-lib/ta-lib-0.4.0-src.tar.gz
tar -xzf ta-lib-0.4.0-src.tar.gz
cd ta-lib/
./configure --prefix=/usr
make
sudo make install
pip install TA-Lib
```

#### Windows
```bash
pip install TA-Lib-Binary
```

#### macOS
```bash
brew install ta-lib
pip install TA-Lib
```

### Step 4: Configure API Credentials

1. Copy `.env.example` to `.env`:
```bash
cp .env.example .env
```

2. Edit `.env` file with your credentials:
```bash
# For Paper Trading (Leave as defaults)
KITE_API_KEY=demo_key
KITE_API_SECRET=demo_secret
KITE_ACCESS_TOKEN=demo_token

# For Live Trading (Get from Zerodha Kite Connect)
KITE_API_KEY=your_actual_api_key
KITE_API_SECRET=your_actual_api_secret
KITE_ACCESS_TOKEN=your_actual_access_token
```

## 🚀 Getting Started

### Quick Start (Paper Trading)
```bash
# Activate virtual environment
source trading_env/bin/activate  # Linux/Mac
# trading_env\Scripts\activate   # Windows

# Run the bot
python main.py

# Follow the interactive setup:
# 1. Select "Paper Trading" mode
# 2. Set initial capital (e.g., ₹1,00,000)
# 3. Choose strategy (recommend "Intraday" for beginners)
# 4. Set risk parameters (default 2% risk per trade)
# 5. Confirm and start trading
```

### Live Trading Setup

#### Step 1: Get Zerodha Kite Connect API
1. Open [Kite Connect](https://kite.trade/) account
2. Create a new app to get API key and secret
3. Generate access token using the login flow

#### Step 2: Configure for Live Trading
```bash
# Edit .env file with real credentials
KITE_API_KEY=your_kite_api_key
KITE_API_SECRET=your_kite_api_secret
KITE_ACCESS_TOKEN=your_kite_access_token
```

#### Step 3: Start Live Trading
```bash
python main.py
# Select "Live Trading" mode
# Start with small capital for testing
```

## 📊 Usage Guide

### Interactive Dashboard
The bot provides a real-time dashboard showing:
- **Portfolio**: Current capital, P&L, returns
- **Positions**: Open positions with real-time P&L
- **Market Overview**: Index movements and sentiment
- **Recent Trades**: Trade history with performance
- **Risk Status**: Current risk metrics and alerts

### Available Strategies

#### 1. Intraday Strategy
- **Best for**: Day trading, quick profits
- **Timeframe**: Minutes to hours
- **Indicators**: RSI, Bollinger Bands, EMA crossovers
- **Risk**: Medium

#### 2. Swing Strategy  
- **Best for**: Multi-day trends
- **Timeframe**: Days to weeks
- **Indicators**: MACD, SMA, support/resistance
- **Risk**: Lower

#### 3. Scalping Strategy
- **Best for**: Quick small profits
- **Timeframe**: Seconds to minutes
- **Indicators**: Very short EMAs, momentum
- **Risk**: Higher frequency

#### 4. ML Strategy
- **Best for**: Data-driven decisions
- **Timeframe**: Variable
- **Method**: XGBoost machine learning
- **Risk**: Depends on model confidence

### Risk Management Features

#### Position Sizing
- **Kelly Criterion**: Optimal position size calculation
- **Fixed Fractional**: Percentage-based sizing
- **Max Position**: Limit per stock and total portfolio

#### Stop Losses
- **Percentage-based**: Fixed percentage from entry
- **ATR-based**: Based on Average True Range
- **Trailing stops**: Follow favorable price movement

#### Portfolio Limits
- **Daily loss limit**: Stop trading if daily loss exceeds limit
- **Maximum drawdown**: Overall portfolio protection
- **Position limits**: Maximum number of open positions

## 🎛️ Configuration

### Risk Settings
```python
# Default settings in .env
RISK_PER_TRADE=0.02      # 2% risk per trade
MAX_DAILY_LOSS=0.05      # 5% maximum daily loss
MAX_POSITIONS=10         # Maximum open positions
```

### Trading Hours
```python
TRADING_START_TIME=09:15  # Market open time
TRADING_END_TIME=15:30    # Market close time
```

### Strategy Parameters
Each strategy can be customized by editing the respective strategy class in `trading_engine.py`.

## 📝 Logging and Monitoring

### Log Files
- **Location**: `logs/trading_YYYYMMDD.log`
- **Content**: All trading activities, errors, and system events
- **Rotation**: New file created daily

### Trade Records
- **Database**: SQLite database (`trading_data.db`)
- **Tables**: trades, portfolio, performance
- **Export**: CSV export functionality available

### Performance Tracking
- **Real-time**: Dashboard shows live performance
- **Historical**: Database stores all historical data
- **Metrics**: Sharpe ratio, win rate, profit factor, drawdown

## 🧪 Testing

### Paper Trading Testing
```bash
# Test with demo data
python main.py --test

# Run specific strategy test
python -c "
from trading_engine import TradingEngine
engine = TradingEngine(paper_mode=True)
engine.set_strategy('intraday')
print('Test successful')
"
```

### API Connection Test
```bash
# Test Zerodha API connection
python -c "
from broker_api import ZerodhaAPI
broker = ZerodhaAPI(paper_mode=False)
print('API connection successful')
"
```

### Market Data Test
```bash
# Test data fetching
python -c "
from market_data import MarketDataProvider
data = MarketDataProvider()
result = data.get_stock_data('RELIANCE', '1d', '1m')
print(f'Data fetched: {len(result)} records')
"
```

## ⚠️ Important Warnings

### Risk Disclaimer
- **Trading involves substantial risk** of financial loss
- **Never invest more** than you can afford to lose
- **Past performance** does not guarantee future results
- **Start with paper trading** before using real money
- **This bot is for educational purposes** and not financial advice

### Technical Considerations
- **Stable internet** connection required for real-time trading
- **Monitor the bot** during trading hours
- **Keep logs** for performance analysis
- **Regular updates** may be needed for API changes

### Legal Compliance
- **Check local regulations** before automated trading
- **Ensure API compliance** with broker terms
- **Tax implications** of trading profits/losses
- **Keep proper records** for tax reporting

## 🔧 Troubleshooting

### Common Issues

#### 1. TA-Lib Installation Errors
```bash
# Ubuntu/Debian
sudo apt-get install python3.9-dev build-essential
pip install --upgrade setuptools wheel
pip install TA-Lib

# Windows
pip uninstall TA-Lib
pip install TA-Lib-Binary
```

#### 2. API Connection Errors
```bash
# Check credentials in .env file
# Ensure API key is valid
# Check internet connection
# Verify market hours
```

#### 3. Data Fetching Issues
```bash
# Yahoo Finance might have rate limits
# Try different symbols
# Check internet connectivity
# Wait and retry
```

#### 4. Permission Errors
```bash
# Linux/Mac
chmod +x main.py
sudo chown -R $USER:$USER trading_bot/

# Windows: Run as administrator
```

### Performance Issues
- **Reduce watchlist size** for faster processing
- **Increase sleep intervals** in main loop
- **Use SSD storage** for better database performance
- **Monitor RAM usage** during operation

## 🔄 Updates and Maintenance

### Regular Maintenance
```bash
# Update dependencies
pip install --upgrade -r requirements.txt

# Clean log files (older than 30 days)
find logs/ -name "*.log" -mtime +30 -delete

# Backup database
cp trading_data.db trading_data_backup_$(date +%Y%m%d).db
```

### Adding New Strategies
1. Create new strategy class inheriting from `BaseStrategy`
2. Implement the `analyze` method
3. Add to strategies dictionary in `TradingEngine`
4. Test thoroughly in paper mode

## 📞 Support

### Getting Help
- **Read logs** in `logs/` directory for error details
- **Check GitHub issues** for common problems
- **Test in paper mode** first
- **Start with small capital** for live trading

### Performance Optimization
- **Monitor CPU/RAM usage** during operation
- **Adjust timeframes** based on system performance
- **Limit concurrent API calls**
- **Use caching** for repeated data requests

## 📈 Advanced Usage

### Multiple Strategies
```python
# Run multiple strategies simultaneously
engine.add_strategy('custom_strategy', CustomStrategy())
engine.set_strategy('custom_strategy')
```

### Custom Indicators
```python
# Add custom technical indicators
def custom_indicator(data):
    # Your custom calculation
    return result

# Use in strategy analysis
```

### Webhook Integration
```python
# Add webhook notifications for trades
# Integrate with Telegram/Discord/Slack
# Send email alerts for important events
```

---

**Happy Trading! 🚀📈**

*Remember: This bot is a tool to assist your trading decisions. Always understand the risks involved and trade responsibly.*
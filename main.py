#!/usr/bin/env python3
"""
AI-Powered Trading Bot for Indian Stock Markets
"""

import asyncio
import os
import sys
from datetime import datetime
from typing import Dict, Any
import signal
import pandas as pd
import numpy as np

# Add current directory to Python path
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from trading_engine import TradingEngine
from utils import logger, config_manager, is_market_open, get_nse_symbols
from rich.console import Console
from rich.panel import Panel
from rich.table import Table
from rich.layout import Layout
from rich.text import Text
from rich import box

console = Console()


class TradingBotInterface:
    """Interactive interface for the trading bot"""

    def __init__(self):
        self.engine = None
        self.running = False

    def display_welcome(self):
        """Display welcome screen"""
        welcome_text = """
🚀 AI-Powered Trading Bot for Indian Stock Markets 🇮🇳
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✨ Features:
• Real-time NSE/BSE data analysis
• Technical/Fundamental/Sentiment Analysis
• Multiple Trading Strategies
• Advanced Risk Management
• Paper & Live Trading Modes

⚠️  Risk Warning: Trading involves substantial risk of loss.
"""
        console.print(Panel(welcome_text, title="Welcome", border_style="green"))

    def get_user_preferences(self) -> Dict[str, Any]:
        """Get user trading preferences"""
        preferences = {}

        # Step 1: Trading mode
        console.print("\n[bold cyan]Step 1: Select Trading Mode[/bold cyan]")
        console.print("1. Paper Trading (Recommended)")
        console.print("2. Live Trading (Real money)")

        while True:
            mode_choice = console.input("\nSelect mode (1 or 2): ").strip()
            if mode_choice == "1":
                preferences['paper_mode'] = True
                break
            elif mode_choice == "2":
                preferences['paper_mode'] = False
                if not config_manager.validate_credentials():
                    console.print("[red]❌ Invalid API credentials. Switching to paper mode.[/red]")
                    preferences['paper_mode'] = True
                else:
                    console.print("[yellow]⚠️ Live trading mode selected. Use at your own risk![/yellow]")
                break
            else:
                console.print("[red]Invalid choice. Please enter 1 or 2.[/red]")

        # Step 2: Capital
        console.print(f"\n[bold cyan]Step 2: Set Initial Capital[/bold cyan]")
        if preferences['paper_mode']:
            default_capital = 100000
        else:
            default_capital = 50000

        while True:
            capital_input = console.input(f"\nEnter initial capital (default ₹{default_capital:,}): ").strip()
            if not capital_input:
                preferences['capital'] = default_capital
                break
            try:
                capital = float(capital_input)
                if capital <= 0:
                    console.print("[red]Capital must be positive.[/red]")
                    continue
                preferences['capital'] = capital
                break
            except ValueError:
                console.print("[red]Invalid number.[/red]")

        # Step 3: Strategy
        console.print(f"\n[bold cyan]Step 3: Select Trading Strategy[/bold cyan]")
        strategies = {
            '1': ('intraday', 'Intraday - Same day buy/sell'),
            '2': ('swing', 'Swing - Hold 2-10 days'),
            '3': ('scalping', 'Scalping - Minutes'),
            '4': ('ml', 'Machine Learning Predictions')
        }
        for key, (_, desc) in strategies.items():
            console.print(f"{key}. {desc}")

        while True:
            choice = console.input("\nSelect strategy (1-4): ").strip()
            if choice in strategies:
                preferences['strategy'] = strategies[choice][0]
                break
            console.print("[red]Invalid choice.[/red]")

        # Step 4: Watchlist
        console.print(f"\n[bold cyan]Step 4: Watchlist[/bold cyan]")
        console.print("Press Enter for default top 20 NSE stocks.")
        wl = console.input("Enter symbols (comma-separated): ").strip()
        if wl:
            preferences['watchlist'] = [s.strip().upper() for s in wl.split(',')]
        else:
            preferences['watchlist'] = None

        return preferences

    def display_dashboard(self, data: Dict[str, Any]):
        """Display dashboard"""
        try:
            layout = Layout()
            header_text = f"🤖 {data['mode']} Mode | Strategy: {data['strategy'].upper()} | {datetime.now():%Y-%m-%d %H:%M:%S}"
            header = Panel(Text(header_text, justify="center"), title="AI Trading Bot", border_style="blue")

            # Portfolio
            portfolio = data.get('portfolio', {})
            cap = portfolio.get('capital', {})
            port_text = f"""
💰 Capital: ₹{cap.get('current', 0):,.2f} ({cap.get('total_return', 0):+.2f}%)
📊 Total P&L: ₹{portfolio.get('performance', {}).get('total_pnl', 0):+,.2f}
📈 Today's P&L: ₹{portfolio.get('performance', {}).get('daily_pnl', 0):+,.2f}
"""
            port_panel = Panel(port_text, title="Portfolio", border_style="green")

            # Status
            market_status = "🟢 OPEN" if is_market_open() else "🔴 CLOSED"
            status_text = f"Market: {market_status}\nEngine: {'RUNNING' if data.get('running') else 'STOPPED'}"
            status_panel = Panel(status_text, title="Status", border_style="blue")

            # Layout
            console.clear()
            console.print(header)
            layout.split_column(
                Layout(port_panel, size=8),
                Layout(status_panel, size=6)
            )
            console.print(layout)
        except Exception as e:
            logger.error(f"Dashboard error: {e}")

    async def run_dashboard_loop(self):
        while self.running and self.engine and self.engine.running:
            self.display_dashboard(self.engine.get_dashboard_data())
            await asyncio.sleep(5)

    async def start_bot(self, prefs: Dict[str, Any]):
        try:
            self.engine = TradingEngine(
                paper_mode=prefs['paper_mode'],
                initial_capital=prefs['capital']
            )
            self.engine.set_strategy(prefs['strategy'])
            if prefs.get('watchlist'):
                self.engine.watchlist = prefs['watchlist']
            self.running = True

            trading_task = asyncio.create_task(self.engine.start_trading())
            dashboard_task = asyncio.create_task(self.run_dashboard_loop())
            await asyncio.wait([trading_task, dashboard_task], return_when=asyncio.FIRST_COMPLETED)

        except KeyboardInterrupt:
            console.print("\n[yellow]🛑 Bot stopped by user[/yellow]")
        finally:
            await self.cleanup()

    async def cleanup(self):
        self.running = False
        if self.engine:
            self.engine.stop_trading()


def run_system_tests() -> Dict[str, Any]:
    results = {}
    try:
        valid = config_manager.validate_credentials()
        results['API Configuration'] = {'status': 'pass' if valid else 'fail'}
    except Exception as e:
        results['API Configuration'] = {'status': 'fail', 'message': str(e)}
    return results


async def main():
    bot = TradingBotInterface()
    bot.display_welcome()
    tests = run_system_tests()
    console.print(tests)
    prefs = bot.get_user_preferences()
    await bot.start_bot(prefs)


if __name__ == "__main__":
    if sys.version_info < (3, 9):
        console.print("[red]❌ Python 3.9+ required[/red]")
        sys.exit(1)
    os.makedirs("logs", exist_ok=True)
    os.makedirs("data_cache", exist_ok=True)
    os.makedirs("models", exist_ok=True)
    try:
        asyncio.run(main())
    except Exception as e:
        logger.error(f"Fatal error: {e}")
        sys.exit(1)

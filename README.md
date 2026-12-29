# MT5 lot size calculator, on the chart

Drag the red line to your stop. The panel says how many lots fit your risk.

![The indicator on a gold chart: the stop is dragged, the lots follow](lot-size.gif)

- **Red** is the stop, **green** the target, **blue** the entry. Pull the stop over the entry and the plan turns into a sell.
- The value of a lot, the size step and the smallest size come from **your broker**, in the currency of your account. Gold, forex, indices, crypto: nothing to look up.
- When even the smallest size risks more than you asked for, the number turns amber and says how much.
- It shows what the target pays for every one you risk, and what the spread costs at this moment.
- It opens no trades and changes none. No DLL, no web requests. One file.

[Try it in the browser first](https://joshautomated.com/free/mt5-lot-size-calculator), on a phone too.

## Install

1. In MetaTrader 5: File, Open Data Folder, then `MQL5`, then `Indicators`.
2. Put `JOSH_Lot_Size.mq5` there. Open it in MetaEditor and press F7. (Or take the ready [.ex5](https://joshautomated.com/free/mt5-lot-size-calculator).)
3. Navigator, right-click Indicators, Refresh. Drag it onto a chart.

On a Mac the folder is hidden: [one line opens it](https://joshautomated.com/help/mt5-mac-mql5-folder).

## Settings

| | |
|---|---|
| Risk per trade | percent of the account, 1 by default. The minus and plus on the panel change it too |
| Or a fixed amount of money | wins over the percentage when it is not 0 |
| The % is taken from | balance or equity |
| Plan for another account size | for a challenge account you do not have yet |
| Show the target line | on or off |
| Panel position, size | drag the panel, or set it here. 0 follows the screen's own scaling |

## The sum

```
lots = risk in money / (distance to the stop x value of one lot per unit of price)
```

rounded **down** to the broker's step. Where the profit currency is the account currency, the value is the contract size. Everywhere else it is the broker's own tick value for a losing trade (`SYMBOL_TRADE_TICK_VALUE_LOSS`).

`OrderCalcProfit` and `OrderCalcMargin` look like the obvious way. Inside an indicator `OrderCalcMargin` answers with error 4014, function not allowed. That is why neither is used here.

## Also free

[MetaTrader 5 on a Linux server](https://github.com/joshautomated/mt5-headless-linux) · [TradingView's ta.* functions in MQL5](https://github.com/joshautomated/ta-for-mql5) · [63 MQL5 errors with the repair](https://joshautomated.com/mql5-errors)

MIT licence. Trading leveraged products can lose more than you expect. This tool does a sum; the decision is yours.

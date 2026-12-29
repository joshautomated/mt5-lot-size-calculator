//+------------------------------------------------------------------+
//|                                              JOSH_Lot_Size.mq5   |
//|  How many lots? Drag the red line to your stop and read the      |
//|  answer on the chart. It opens no trades and changes none.       |
//|                                                                  |
//|  MIT licence. Copyright JOSH AUTOMATED.                          |
//|  https://joshautomated.com/free/mt5-lot-size-calculator          |
//+------------------------------------------------------------------+
#property copyright   "JOSH AUTOMATED, MIT licence"
#property link        "https://joshautomated.com/free/mt5-lot-size-calculator"
#property version     "1.00"
#property description "Drag the red line to your stop. The panel says how many lots fit your risk."
#property description "Works on any instrument, in the currency of your account. It opens no trades and changes none."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

enum ENUM_JLS_BASE
  {
   JLS_BALANCE,   // Balance
   JLS_EQUITY     // Equity
  };

input group "Risk"
input double        InpRisk    = 1.0;          // Risk per trade, % of the account
input double        InpMoney   = 0.0;          // Or a fixed amount of money (0: use the %)
input ENUM_JLS_BASE InpBase    = JLS_BALANCE;  // The % is taken from
input double        InpAccount = 0.0;          // Plan for another account size (0: this account)
input group "Look"
input bool          InpTarget  = true;         // Show the target line
input int           InpX       = 18;           // Panel: from the left
input int           InpY       = 34;           // Panel: from the top
input double        InpScale   = 0.0;          // Size (0: automatic, 1.25: larger)

#define P "JLS_"
enum { ENTRY, STOP, TARGET, NONE };
const color CBLUE = C'59,130,246', CRED = C'229,72,77', CGREEN = C'47,181,116', CAMBER = C'243,192,107';
const color CTEXT = C'255,255,255', CSOFT = C'159,176,204', CBACK = C'11,18,36', CEDGE = C'44,62,98', CKEY = C'25,36,62';

double g_price[3];              // the three lines
bool   g_market = true;         // the entry follows the market until somebody moves it
bool   g_buy    = true;
double g_risk   = 1.0, g_k = 1.0;
int    g_x = 0, g_y = 0, g_w = 0, g_h = 0, g_drag = NONE, g_dx = 0, g_dy = 0, g_tagw[3], g_tagy[3];
bool   g_down = false, g_panel = false, g_moved = false, g_ready = false, g_flip = false, g_scroll = true;
double g_ratio = 2.0;            // what the target paid for every one at risk when the drag began
uint   g_px[], g_base[];        // the picture that is being drawn, and the panel without its words
int    g_pw = 0, g_ph = 0, g_bw = 0, g_bh = 0, g_cw = 0, g_ch = 0;
double g_max = 0, g_min = 0;    // the chart as it stands: its size and its prices. Asked once, not at every move of the mouse
string g_said[3];
ulong  g_last = 0;

//+------------------------------------------------------------------+
//| Drawing: rounded boxes, the loop and text on a picture           |
//+------------------------------------------------------------------+
void Paper(const int w, const int h) { g_pw = w; g_ph = h; ArrayResize(g_px, w * h); ArrayInitialize(g_px, 0); }
void Dot(const int x, const int y, const color c, double a)
  {
   if(x < 0 || y < 0 || x >= g_pw || y >= g_ph || a <= 0) return;
   if(a > 1) a = 1;
   const int i = y * g_pw + x; const uint o = g_px[i]; const double b = (o >> 24) / 255.0, t = a + b * (1 - a);
   const double r = ((c & 0xFF) * a + ((o >> 16) & 0xFF) * b * (1 - a)) / t, g = (((c >> 8) & 0xFF) * a + ((o >> 8) & 0xFF) * b * (1 - a)) / t, l = (((c >> 16) & 0xFF) * a + (o & 0xFF) * b * (1 - a)) / t;
   g_px[i] = ((uint)MathRound(t * 255) << 24) | ((uint)MathRound(r) << 16) | ((uint)MathRound(g) << 8) | (uint)MathRound(l);
  }
void Box(const double x, const double y, const double w, const double h, const double r, const color c, const double a = 1.0)
  {
   const double cx = x + w / 2, cy = y + h / 2;
   for(int j = (int)MathFloor(y); j < (int)MathCeil(y + h); j++)
      for(int i = (int)MathFloor(x); i < (int)MathCeil(x + w); i++)
        {
         const double qx = MathMax(MathAbs(i + .5 - cx) - w / 2 + r, 0), qy = MathMax(MathAbs(j + .5 - cy) - h / 2 + r, 0);
         Dot(i, j, c, a * MathMin(1.0, MathMax(0.0, .5 + r - MathSqrt(qx * qx + qy * qy))));
        }
  }
void Loop(const double cx, const double cy, const double w, const double thick)   // the sign: a loop without an end
  {
   double X[], Y[]; const int n = 72; ArrayResize(X, n + 1); ArrayResize(Y, n + 1);
   for(int i = 0; i <= n; i++) { const double t = 2 * M_PI * i / n, d = 1 + MathSin(t) * MathSin(t); X[i] = cx + w / 2 * MathCos(t) / d; Y[i] = cy + w / 2 * 1.15 * MathSin(t) * MathCos(t) / d; }
   for(int y = (int)(cy - w / 3); y <= (int)(cy + w / 3); y++)
      for(int x = (int)(cx - w / 2 - 3); x <= (int)(cx + w / 2 + 3); x++)
        {
         double m = 1e9;
         for(int i = 0; i < n; i++)
           {
            const double vx = X[i + 1] - X[i], vy = Y[i + 1] - Y[i], ux = x + .5 - X[i], uy = y + .5 - Y[i], q = MathMax(0.0, MathMin(1.0, (ux * vx + uy * vy) / MathMax(1e-9, vx * vx + vy * vy)));
            const double ex = ux - q * vx, ey = uy - q * vy; m = MathMin(m, ex * ex + ey * ey);
           }
         const double k = MathMax(0.0, MathMin(1.0, (x - cx) / w + .5));
         const color c = (color)((int)(110 + 40 * k) | ((int)(160 + 50 * k) << 8) | (255 << 16));
         Dot(x, y, c, MathMin(1.0, MathMax(0.0, thick / 2 + .5 - MathSqrt(m))));
        }
  }
void Pen(const double size, const bool bold) { TextSetFont("Segoe UI", (int)MathRound(size), bold ? FW_SEMIBOLD : FW_NORMAL); }
int Say(const string s, const double x, const double y, const double size, const bool bold, const color c, const uint anchor = TA_LEFT | TA_TOP)
  {
   uint w = 0, h = 0;
   Pen(size, bold);
   TextGetSize(s, w, h); TextOut(s, (int)MathRound(x), (int)MathRound(y), anchor, g_px, g_pw, g_ph, ColorToARGB(c, 255), COLOR_FORMAT_ARGB_NORMALIZE);
   return (int)w;
  }
void Show(const string name, const int x, const int y, const string tip = "")
  {
   const string o = P + name;
   ResourceCreate("::" + o, g_px, g_pw, g_ph, 0, 0, g_pw, COLOR_FORMAT_ARGB_NORMALIZE);
   if(ObjectFind(0, o) < 0)
     {
      ObjectCreate(0, o, OBJ_BITMAP_LABEL, 0, 0, 0); ObjectSetInteger(0, o, OBJPROP_CORNER, CORNER_LEFT_UPPER); ObjectSetInteger(0, o, OBJPROP_SELECTABLE, false); ObjectSetInteger(0, o, OBJPROP_HIDDEN, true); ObjectSetInteger(0, o, OBJPROP_ZORDER, 10);
     }
   ObjectSetString(0, o, OBJPROP_TOOLTIP, tip == "" ? "\n" : tip); ObjectSetString(0, o, OBJPROP_BMPFILE, "::" + o); ObjectSetInteger(0, o, OBJPROP_XDISTANCE, x); ObjectSetInteger(0, o, OBJPROP_YDISTANCE, y);
  }
//+------------------------------------------------------------------+
//| Numbers                                                          |
//+------------------------------------------------------------------+
string Thousands(const double v, const int digits)
  {
   string s = DoubleToString(MathAbs(v), digits), t = ""; int dot = StringFind(s, "."); string a = dot < 0 ? s : StringSubstr(s, 0, dot), b = dot < 0 ? "" : StringSubstr(s, dot);
   while(StringLen(a) > 3) { t = "," + StringSubstr(a, StringLen(a) - 3) + t; a = StringSubstr(a, 0, StringLen(a) - 3); }
   return a + t + b;
  }
string Money(const double v)
  {
   const string c = AccountInfoString(ACCOUNT_CURRENCY), n = Thousands(v, MathAbs(v) < 100 ? 2 : 0);
   return c == "USD" ? "$" + n : c == "EUR" ? "€" + n : c == "GBP" ? "£" + n : c == "JPY" ? "¥" + n : n + " " + c;
  }
double Tidy(const double p) { const double t = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE); return NormalizeDouble(t > 0 ? MathRound(p / t) * t : p, _Digits); }
double Market(const bool buy) { const double p = SymbolInfoDouble(_Symbol, buy ? SYMBOL_ASK : SYMBOL_BID); return p > 0 ? p : iClose(_Symbol, _Period, 0); }
// what one lot earns or loses between two prices, in the money of the account
double PerLot(const double from, const double to, const bool win)
  {
   const double move = MathAbs(to - from), tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE); const int m = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_CALC_MODE);
   if((m == SYMBOL_CALC_MODE_FOREX || m == SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE || m == SYMBOL_CALC_MODE_CFD || m == SYMBOL_CALC_MODE_CFDLEVERAGE) && SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT) == AccountInfoString(ACCOUNT_CURRENCY))
      return move * SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);                    // no currency to change: the contract size says it exactly
   double v = SymbolInfoDouble(_Symbol, win ? SYMBOL_TRADE_TICK_VALUE_PROFIT : SYMBOL_TRADE_TICK_VALUE_LOSS); if(v <= 0) v = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   return tick > 0 ? move / tick * v : 0;                                                     // otherwise the broker's own value of a tick
  }
double Account() { return InpAccount > 0 ? InpAccount : InpBase == JLS_EQUITY ? AccountInfoDouble(ACCOUNT_EQUITY) : AccountInfoDouble(ACCOUNT_BALANCE); }
string Distance(const double d)   // pips where people count in pips, points of the price elsewhere
  {
   const int mode = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_CALC_MODE); double pip = 0;
   if(StringFind(_Symbol, "XAU") >= 0 || StringFind(_Symbol, "GOLD") >= 0) pip = .1;
   else if(StringFind(_Symbol, "XAG") >= 0) pip = .01;
   else if(mode == SYMBOL_CALC_MODE_FOREX || mode == SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE) pip = (_Digits == 3 || _Digits == 5) ? 10 * _Point : _Point;
   return pip > 0 ? Thousands(d / pip, 1) + " pips" : Thousands(d, MathMin(_Digits, 2)) + " points";
  }
double Usual()   // a first stop that fits the chart: one and a half average candles
  {
   MqlRates r[]; const int n = CopyRates(_Symbol, _Period, 1, 14, r); double s = 0;
   for(int i = 0; i < n; i++) s += r[i].high - r[i].low;
   return n > 0 && s > 0 ? MathMax(1.5 * s / n, 20 * _Point) : MathMax(Market(true) * .003, 20 * _Point);
  }
//+------------------------------------------------------------------+
//| The lines, their tags and the panel                              |
//+------------------------------------------------------------------+
void Fresh(const bool buy)
  {
   g_buy = buy; const double e = g_market || g_price[ENTRY] <= 0 ? Market(buy) : g_price[ENTRY], d = MathMin(Usual(), Room(buy, e));
   g_price[ENTRY] = Tidy(e); g_price[STOP] = Tidy(buy ? e - d : e + d); g_price[TARGET] = Tidy(buy ? e + 2 * d : e - 2 * d);
  }
double Room(const bool buy, const double e)   // the widest stop whose three lines all fit on the chart as it stands
  {
   View(); const double up = g_max - e, dn = e - g_min, d = MathMin((buy ? dn : up) * .8, (buy ? up : dn) * .42);
   return MathMax(d, 20 * _Point);
  }
void Line(const int i, const color c, const ENUM_LINE_STYLE style)
  {
   const string o = P + "line" + IntegerToString(i);
   if(ObjectFind(0, o) < 0) { ObjectCreate(0, o, OBJ_HLINE, 0, 0, g_price[i]); ObjectSetInteger(0, o, OBJPROP_SELECTABLE, false); ObjectSetInteger(0, o, OBJPROP_HIDDEN, true); ObjectSetInteger(0, o, OBJPROP_BACK, false); ObjectSetString(0, o, OBJPROP_TOOLTIP, "\n"); }
   ObjectSetDouble(0, o, OBJPROP_PRICE, g_price[i]); ObjectSetInteger(0, o, OBJPROP_COLOR, c); ObjectSetInteger(0, o, OBJPROP_STYLE, style); ObjectSetInteger(0, o, OBJPROP_WIDTH, i == STOP ? 2 : 1);
  }
void View() { g_cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS); g_ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS); g_max = ChartGetDouble(0, CHART_PRICE_MAX); g_min = ChartGetDouble(0, CHART_PRICE_MIN); }
int    YOf(const double price) { return g_max > g_min ? (int)MathRound((g_max - price) / (g_max - g_min) * g_ch) : 0; }
double PriceAt(const int y) { return g_ch > 0 ? g_max - (g_max - g_min) * y / g_ch : 0; }
void Tag(const int i, const string text, const color c, const string tip)
  {
   const int h = (int)MathRound(25 * g_k); const string o = P + "tag" + IntegerToString(i);
   if(g_said[i] != text || ObjectFind(0, o) < 0)
     {
      Pen(14 * g_k, true); uint tw = 0, th = 0; TextGetSize(text, tw, th);
      const int w = (int)tw + (int)MathRound(34 * g_k); Paper(w, h); Box(0, 0, w, h, 7 * g_k, c);
      for(int k = -1; k <= 1; k++) Box(9 * g_k, h / 2.0 + k * 4 * g_k - .8 * g_k, 9 * g_k, 1.6 * g_k, .8 * g_k, CTEXT, .75);   // the grip
      Say(text, 24 * g_k, h / 2.0, 14 * g_k, true, CTEXT, TA_LEFT | TA_VCENTER); g_tagw[i] = w; g_said[i] = text; Show("tag" + IntegerToString(i), g_cw - w - (int)(12 * g_k), g_tagy[i] - h / 2, tip);
     }
   g_tagy[i] = (int)MathMax(h / 2 + 2, MathMin(g_ch - h / 2 - 2, YOf(g_price[i])));                                              // a tag never leaves the chart, so its line can always be fetched back
   ObjectSetInteger(0, o, OBJPROP_XDISTANCE, g_cw - g_tagw[i] - (int)(12 * g_k)); ObjectSetInteger(0, o, OBJPROP_YDISTANCE, g_tagy[i] - h / 2);
  }
int Keep(const int v, const int most) { return MathMax(0, MathMin(v, MathMax(0, most))); }   // the panel stays on the chart
void Base()   // the panel without its words: drawn once, copied afterwards
  {
   Paper(g_w, g_h); Box(0, 0, g_w, g_h, 16 * g_k, CEDGE); Box(1, 1, g_w - 2, g_h - 2, 15 * g_k, CBACK); Loop(g_w - 33 * g_k, 26.5 * g_k, 30 * g_k, 3.2 * g_k);
   const double by = g_h / g_k - 47; Box(14 * g_k, by * g_k, g_w - 28 * g_k, 34 * g_k, 10 * g_k, CKEY);
   if(InpMoney <= 0)
     {
      Box(17 * g_k, (by + 3) * g_k, 44 * g_k, 28 * g_k, 8 * g_k, CEDGE); Box(g_w - 61 * g_k, (by + 3) * g_k, 44 * g_k, 28 * g_k, 8 * g_k, CEDGE);
      Box(32 * g_k, (by + 16) * g_k, 14 * g_k, 2 * g_k, g_k, CTEXT); Box(g_w - 46 * g_k, (by + 16) * g_k, 14 * g_k, 2 * g_k, g_k, CTEXT); Box(g_w - 40 * g_k, (by + 10) * g_k, 2 * g_k, 14 * g_k, g_k, CTEXT);
     }
   ArrayResize(g_base, g_w * g_h); ArrayCopy(g_base, g_px, 0, 0, g_w * g_h); g_bw = g_w; g_bh = g_h;
  }
void Row(const string a, const string b, const double y, const color c = clrNONE)
  {
   Say(a, 18 * g_k, y * g_k, 15 * g_k, false, CSOFT, TA_LEFT | TA_VCENTER); Say(b, g_pw - 18 * g_k, y * g_k, 15 * g_k, true, c == clrNONE ? CTEXT : c, TA_RIGHT | TA_VCENTER);
  }
void Refresh(const uint gap = 0)   // gap: not again within so many milliseconds
  {
   if(!g_ready) return;
   const ulong now = GetTickCount64(); if(gap > 0 && now - g_last < gap) return; g_last = now;
   if(g_market) g_price[ENTRY] = Tidy(Market(g_buy));
   const double e = g_price[ENTRY]; double s = g_price[STOP];
   if((g_buy && s >= e) || (!g_buy && s <= e)) { Fresh(g_buy); s = g_price[STOP]; }   // the price ran through the stop: start again
   if((g_buy && g_price[TARGET] <= e) || (!g_buy && g_price[TARGET] >= e)) g_price[TARGET] = Tidy(e + 2 * (e - s));
   // the answer
   const double acc = Account(), want = InpMoney > 0 ? InpMoney : acc * g_risk / 100.0, lose = PerLot(e, s, false), earn = PerLot(e, g_price[TARGET], true);
   const double lo = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), hi = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), step = MathMax(1e-8, SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP));
   const int dg = (int)MathMax(0, MathCeil(-MathLog10(step) - 1e-9)); double lots = lose > 0 ? MathFloor(want / lose / step + 1e-9) * step : 0; const bool small = lots < lo - 1e-9, big = lots > hi; if(big) lots = hi; if(small) lots = lo;
   const double loss = lots * lose, gain = lots * earn, pct = acc > 0 ? loss / acc * 100 : 0, r = lose > 0 ? earn / lose : 0; const double spread = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   // lines and tags
   Line(ENTRY, CBLUE, g_market ? STYLE_DOT : STYLE_SOLID); Line(STOP, CRED, STYLE_SOLID); if(InpTarget) Line(TARGET, CGREEN, STYLE_SOLID);
   Tag(ENTRY, g_market ? (g_buy ? "Buy now" : "Sell now") : (g_buy ? "Buy here" : "Sell here"), CBLUE, "Drag it for a pending order. Click it to follow the market again.");
   Tag(STOP, "Stop  −" + Money(loss), CRED, "Drag it to your stop. Above the entry it plans a sell."); if(InpTarget) Tag(TARGET, "Target  +" + Money(gain), CGREEN, "Drag it to your target.");
   // the panel
   g_w = (int)MathRound(272 * g_k); g_h = (int)MathRound((InpTarget ? 268 : 242) * g_k); if(g_bw != g_w || g_bh != g_h) Base();
   g_pw = g_w; g_ph = g_h; ArrayResize(g_px, g_w * g_h); ArrayCopy(g_px, g_base, 0, 0, g_w * g_h);
   const string side = g_buy ? "BUY" : "SELL"; Box(16 * g_k, 15 * g_k, (g_buy ? 46 : 50) * g_k, 23 * g_k, 7 * g_k, g_buy ? CGREEN : CRED); Say(side, (16 + (g_buy ? 23 : 25)) * g_k, 26.5 * g_k, 13 * g_k, true, CTEXT, TA_CENTER | TA_VCENTER);
   Say(_Symbol, (g_buy ? 71 : 75) * g_k, 26.5 * g_k, 15 * g_k, false, CSOFT, TA_LEFT | TA_VCENTER);
   const int nw = Say(DoubleToString(lots, dg), 17 * g_k, 76 * g_k, 54 * g_k, true, small ? CAMBER : CTEXT, TA_LEFT | TA_VCENTER); Say(lots == 1 ? "lot" : "lots", 25 * g_k + nw, 86 * g_k, 19 * g_k, false, CSOFT, TA_LEFT | TA_VCENTER);
   double y = 122; Row(small ? "Smallest size risks" : big ? "Largest size risks" : "You risk", Money(loss) + "  ·  " + DoubleToString(pct, 2) + "%", y, small ? CAMBER : clrNONE); y += 26;
   Row("Stop", Distance(MathAbs(e - s)), y); y += 26; if(InpTarget) { Row("Target", DoubleToString(r, 1) + " to 1", y); y += 26; }
   Row("Spread costs", spread > 0 ? Money(lots * PerLot(0, spread, false)) : "–", y);
   Say(InpMoney > 0 ? "Fixed: " + Money(InpMoney) : "Risk " + DoubleToString(g_risk, 2) + "%", g_w / 2.0, g_h - 30 * g_k, 15 * g_k, true, CTEXT, TA_CENTER | TA_VCENTER);
   if(g_cw > g_w && g_ch > g_h) { g_x = Keep(g_x, g_cw - g_w); g_y = Keep(g_y, g_ch - g_h); }
   Show("panel", g_x, g_y, small ? "The stop is wide for this account: even the smallest size risks more than you asked for." : ""); ChartRedraw();
  }
//+------------------------------------------------------------------+
//| Start, stop, prices, mouse                                       |
//+------------------------------------------------------------------+
string Key(const string n) { return P + IntegerToString(ChartID()) + "." + n; }
double Hash() { double h = 0; for(int i = 0; i < StringLen(_Symbol); i++) h = MathMod(h * 31 + StringGetCharacter(_Symbol, i), 1000003); return h; }
double Set() { return InpRisk * 1000 + InpX * 7 + InpY * 13; }
int OnInit()
  {
   g_k = InpScale > 0 ? InpScale : MathMax(1.0, TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 96.0); g_x = InpX; g_y = InpY; g_risk = MathMax(.01, InpRisk); g_market = true;
   g_scroll = ChartGetInteger(0, CHART_MOUSE_SCROLL) != 0;
   if(ChartGetInteger(0, CHART_SHOW_ONE_CLICK) != 0 && g_y < 100) g_y += 80;          // below MetaTrader's own one click buttons
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true); ArrayInitialize(g_price, 0); ArrayInitialize(g_tagw, 0); ArrayInitialize(g_tagy, 0);
   if(GlobalVariableCheck(Key("sym")) && GlobalVariableGet(Key("sym")) == Hash())   // another timeframe, new settings or a restart: the plan stays where it was
     {
      for(int i = 0; i < 3; i++) g_price[i] = GlobalVariableGet(Key("p" + IntegerToString(i)));
      g_market = GlobalVariableGet(Key("m")) > 0; g_buy = GlobalVariableGet(Key("b")) > 0;
      if(GlobalVariableGet(Key("s")) == Set()) { g_risk = GlobalVariableGet(Key("r")); g_x = (int)GlobalVariableGet(Key("x")); g_y = (int)GlobalVariableGet(Key("y")); }
     }
   IndicatorSetString(INDICATOR_SHORTNAME, "JOSH Lot Size"); EventSetTimer(1); return INIT_SUCCEEDED;
  }
void OnDeinit(const int reason)
  {
   EventKillTimer(); const bool keep = reason != REASON_REMOVE && reason != REASON_CHARTCLOSE && reason != REASON_RECOMPILE;
   if(keep && g_ready)
     {
      for(int i = 0; i < 3; i++) GlobalVariableSet(Key("p" + IntegerToString(i)), g_price[i]);
      GlobalVariableSet(Key("sym"), Hash()); GlobalVariableSet(Key("m"), g_market); GlobalVariableSet(Key("b"), g_buy); GlobalVariableSet(Key("r"), g_risk); GlobalVariableSet(Key("x"), g_x); GlobalVariableSet(Key("y"), g_y); GlobalVariableSet(Key("s"), Set());
     }
   if(!keep) GlobalVariablesDeleteAll(P + IntegerToString(ChartID()) + ".");
   ObjectsDeleteAll(0, P); ResourceFree("::" + P + "panel"); for(int i = 0; i < 3; i++) ResourceFree("::" + P + "tag" + IntegerToString(i)); ChartSetInteger(0, CHART_MOUSE_SCROLL, g_scroll); ChartRedraw();
  }
void Begin()
  {
   if(g_ready || Market(true) <= 0 || Bars(_Symbol, _Period) < 3) return; View();
   if(g_price[STOP] <= 0) { const double e = Market(true); Fresh(Room(true, e) >= MathMin(Usual(), Room(false, e))); }
   g_ready = true; Refresh();
  }
void Pulse() { Begin(); if(g_ready && g_drag == NONE && GetTickCount64() - g_last >= 200) { View(); Refresh(); } }
void OnTimer() { Pulse(); }
int OnCalculate(const int total, const int prev, const int begin, const double &price[]) { Pulse(); return total; }
void OnChartEvent(const int id, const long &lp, const double &dp, const string &sp)
  {
   if(!g_ready) return;
   if(id == CHARTEVENT_CHART_CHANGE) { View(); Refresh(); return; }
   if(id != CHARTEVENT_MOUSE_MOVE) return;
   const int x = (int)lp, y = (int)dp; const bool left = ((int)StringToInteger(sp) & 1) == 1;
   if(left && !g_down)
     {
      g_down = true; g_drag = NONE; g_panel = false; g_moved = false; g_flip = false; g_dx = x; g_dy = y; g_ratio = MathAbs(g_price[TARGET] - g_price[ENTRY]) / MathMax(_Point, MathAbs(g_price[ENTRY] - g_price[STOP]));
      if(x >= g_x && x < g_x + g_w && y >= g_y && y < g_y + g_h)
        {
         const double px = (x - g_x) / g_k, py = (y - g_y) / g_k, w = g_w / g_k, b = g_h / g_k - 47;
         if(py >= b && InpMoney <= 0) { if(px < 66) g_risk = MathMax(.05, g_risk > .25 ? g_risk - .25 : g_risk - .05); else if(px > w - 66) g_risk = MathMin(100, g_risk >= .25 ? g_risk + .25 : g_risk + .05); Refresh(); }
         else { g_panel = true; g_dx = x - g_x; g_dy = y - g_y; }
         ChartSetInteger(0, CHART_MOUSE_SCROLL, false);
        }
      else
        {
         double best = 10 * g_k; const int order[3] = { STOP, TARGET, ENTRY };
         for(int i = 0; i < 3; i++)
           {
            const int l = order[i], ly = YOf(g_price[l]); if(l == TARGET && !InpTarget) continue;
            const bool tag = x > g_cw - g_tagw[l] - 16 * g_k && MathAbs(y - g_tagy[l]) <= 14 * g_k;
            const double d = tag ? MathAbs(y - g_tagy[l]) / 3.0 : MathAbs(y - ly); if(d < best) { best = d; g_drag = l; }
           }
         if(g_drag != NONE) ChartSetInteger(0, CHART_MOUSE_SCROLL, false);
        }
      return;
     }
   if(left && g_panel) { g_x = Keep(x - g_dx, g_cw - g_w); g_y = Keep(y - g_dy, g_ch - g_h); ObjectSetInteger(0, P + "panel", OBJPROP_XDISTANCE, g_x); ObjectSetInteger(0, P + "panel", OBJPROP_YDISTANCE, g_y); ChartRedraw(); return; }
   if(left && g_drag != NONE)
     {
      if(!g_moved && MathAbs(y - g_dy) < 3) return;
      if(y < 0 || y > g_ch) return;
      const double p = Tidy(PriceAt(y)); g_moved = true;
      if(g_drag == ENTRY) { const double off = p - g_price[ENTRY]; g_market = false; g_price[ENTRY] = p; g_price[STOP] = Tidy(g_price[STOP] + off); g_price[TARGET] = Tidy(g_price[TARGET] + off); }   // the plan moves as one
      else if(g_drag == STOP)
        {
         const double e = g_price[ENTRY]; if(p == e) return;
         if((p < e) != g_buy) { g_buy = p < e; g_flip = true; }                      // across the entry: the other direction
         g_price[STOP] = p; if(g_flip) g_price[TARGET] = Tidy(e + (e - p) * g_ratio);  // and the target goes along, as far as it was before
        }
      else if((g_buy && p > g_price[ENTRY]) || (!g_buy && p < g_price[ENTRY])) g_price[TARGET] = p;
      Refresh(15); return;
     }
   if(!left && g_down)
     {
      const bool redo = g_drag != NONE; if(g_drag == ENTRY && !g_moved) g_market = true;
      if(redo) Refresh();
      g_down = false; g_drag = NONE; g_panel = false; ChartSetInteger(0, CHART_MOUSE_SCROLL, g_scroll);
     }
  }
//+------------------------------------------------------------------+

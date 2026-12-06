#property copyright "Custom EA - V7.00 (Lean Hybrid: SuperTrend, ER, Anti-Overextended & Adaptive ATR Streak)"
#property version   "7.00"

#include <Trade\Trade.mqh>
CTrade trade;

//================== ENUM ==================
enum ENUM_STREAK_CALC_MODE
  {
   STREAK_CALC_OPEN_CLOSE,  // Open candle pertama ke Close candle terakhir streak
   STREAK_CALC_HIGH_LOW     // High tertinggi ke Low terendah seluruh streak
  };

//================== GROUP 1: LAYER 1 (MARKET INSTANT) ==================
input group "=== 1. Layer 1 - Market Instant ==="
input bool   L1_UseLayer             = true;
input bool   L1_ReverseMode          = false;
input int    L1_StreakCount          = 2;
input ENUM_STREAK_CALC_MODE L1_StreakCalcMode = STREAK_CALC_OPEN_CLOSE;
input int    L1_MaxConsecutiveTrades = 4;       // Maks trade per 1 fase gelombang tren
input bool   L1_UseStaticLot         = false;
input double L1_StaticLotSize        = 0.02;
input double L1_RiskPercentPerTrade  = 0.5;     // Split Hybrid: 0.5% L1 + 0.5% L2 = 1.0% total
input bool   L1_UseStaticSL          = false;
input double L1_StaticSL_ATR         = 1.5;     // Static SL berbasis kelipatan ATR
input double L1_RRR                  = 1.5;
input bool   L1_UseBreakeven         = true;
input double L1_BE_TriggerR          = 0.7;     // Profit (R) untuk aktifkan Breakeven
input double L1_BE_LockR             = 0.05;    // Profit (R) yang dikunci saat BE (+tutup biaya)
input bool   L1_UseTrailingStop      = true;
input double L1_TrailStartR          = 1.0;     // Profit (R) untuk mulai Trailing
input double L1_TrailDistR           = 0.5;     // Jarak Trailing (R) dari harga aktif
input bool   L1_UseMaxHoldBars       = true;
input int    L1_MaxHoldBars          = 12;
input bool   L1_MaxHoldOnlyLosing    = true;    // true = hanya tutup jika masih rugi/stagnan

//================== GROUP 2: LAYER 2 (PENDING LIMIT PULLBACK) ==================
input group "=== 2. Layer 2 - Pending Limit Pullback ==="
input bool   L2_UseLayer             = true;
input bool   L2_ReverseMode          = false;
input int    L2_StreakCount          = 2;
input ENUM_STREAK_CALC_MODE L2_StreakCalcMode = STREAK_CALC_HIGH_LOW;
input double L2_RetracePercent       = 40.0;    // Persentase pullback ke dalam streak
input int    L2_MaxConsecutiveTrades = 4;       // Maks trade per 1 fase gelombang tren
input bool   L2_UseStaticLot         = false;
input double L2_StaticLotSize        = 0.02;
input double L2_RiskPercentPerTrade  = 0.5;
input bool   L2_UseStaticSL          = false;
input double L2_StaticSL_ATR         = 1.5;
input double L2_RRR                  = 1.5;
input bool   L2_UseBreakeven         = true;
input double L2_BE_TriggerR          = 0.7;
input double L2_BE_LockR             = 0.05;
input bool   L2_UseTrailingStop      = true;
input double L2_TrailStartR          = 1.0;
input double L2_TrailDistR           = 0.5;
input int    L2_LimitExpireBars      = 1;       // Masa berlaku pending limit (dalam bar)
input bool   L2_UseMaxHoldBars       = true;
input int    L2_MaxHoldBars          = 12;
input bool   L2_MaxHoldOnlyLosing    = true;

//================== GROUP 3: ADAPTIVE CANDLE & SL QUALITY ==================
input group "=== 3. Adaptive Candle & SL Quality (ATR) ==="
input int    ATR_Period              = 20;      // Periode ATR global (adaptif lintas tahun)
input bool   UseStreakATRFilter      = true;    // Filter ukuran streak berbasis ATR sebelum streak
input double MinStreakATR            = 0.8;     // Min panjang streak (x ATR) - buang noise
input double MaxStreakATR            = 2.5;     // Max panjang streak (x ATR) - buang climax
input bool   UseCandleQualityFilter  = true;    // Cek Close tembus candle sebelumnya + anti wick panjang
input double MaxAdverseWickRatio     = 0.30;    // Max rasio sumbu penolakan (0.30 = maks 30% candle)
input double SL_BufferATR            = 0.20;    // Ruang napas SL anti stop-hunt (x ATR)
input double MinSL_ATR               = 0.50;    // Batas minimal jarak SL (x ATR)

//================== GROUP 4: HYBRID TREND, WAVE & REGIME ==================
input group "=== 4. Hybrid Trend, Wave & Anti-Sideways ==="
input bool            UseSuperTrend  = true;           // Arah tren non-repaint & reset kuota gelombang
input ENUM_TIMEFRAMES ST_Timeframe   = PERIOD_CURRENT; // Timeframe SuperTrend
input int             ST_Period      = 10;             // Periode ATR SuperTrend
input double          ST_Multiplier  = 3.0;            // Multiplier SuperTrend

input bool   UseAntiOverextended     = true;    // Anti-Pucuk berbasis jarak ke EMA (otomatis jadi arah tren jika SuperTrend OFF)
input int    EMA_Period              = 20;      // Periode EMA
input double MaxDistEMA_ATR          = 2.0;     // Maks jarak Close dari EMA (x ATR)

input bool   UseEfficiencyFilter     = true;    // Anti-Sideways berbasis Kaufman Efficiency Ratio
input int    ER_Period               = 14;      // Periode Kaufman ER
input double MinER                   = 0.35;    // Min ER (0.0–1.0; makin besar makin lurus/trending)

//================== GROUP 5: RISK, SPREAD & DAILY P/L LIMIT ==================
input group "=== 5. Risk, Spread & Daily P/L Limit ==="
input bool   UseSpreadFilter            = true;
input double MaxSpreadATR               = 0.15;   // Maks spread (x ATR; mis. 0.15 = maks 15% rata-rata candle)
input int    MaxTotalOpenPositions      = 6;      // Maks total posisi aktif (+ pending)
input double MaxTotalOpenRiskPercent    = 3.0;    // Maks total risiko terbuka (%; 0 = nonaktif; posisi BE = 0%)
input int    CooldownBars               = 1;      // Jeda bar antar entry per layer (0 = tanpa jeda)
input double MaxLotCap                  = 0.0;    // Batas atas lot pengaman (0 = ikuti max broker)
input int    MagicNumber                = 777070;

input bool   UseDailyProfitLossLimit    = true;
input double DailyProfitTargetPercent   = 10.0;   // Target Profit Harian (%) (0 = Nonaktif)
input double DailyMaxLossPercent        = 5.0;    // Max Loss Harian (%) (0 = Nonaktif, isi positif)
input bool   IncludeFloatingInDailyPL   = true;   // Ikut hitung perubahan Floating P/L hari ini
input bool   CloseAllOnDailyLimitHit    = true;   // Tutup semua posisi & pending saat limit tercapai

//================== GROUP 6: TIME FILTER, WEEKEND & OPTIMIZATION WR ==================
input group "=== 6. Time Filter, Weekend & Optimization WR ==="
input bool UseWeekendClose                = true;
input int  WeekendCloseHour               = 20;   // Jam Server Broker (hari Jumat)
input bool BlockNewTradeAfterWeekendClose = true;

input bool UseSessionFilter    = false;           // Jam mengikuti Server Broker
input bool EnableAsianSession  = true;
input int  AsianStartHour      = 0;
input int  AsianEndHour        = 7;
input bool EnableLondonSession = true;
input int  LondonStartHour     = 7;
input int  LondonEndHour       = 16;
input bool EnableUSSession     = true;
input int  USStartHour         = 14;
input int  USEndHour           = 23;

input bool UseDayFilter   = false;
input bool TradeMonday    = true;
input bool TradeTuesday   = true;
input bool TradeWednesday = true;
input bool TradeThursday  = true;
input bool TradeFriday    = true;
input bool TradeSaturday  = false;
input bool TradeSunday    = false;

input int  TesterMinTrades     = 0;     // Min trade agar WR tampil di Custom (0 = tampilkan WR asli)
input bool TesterRequireProfit = false; // true = jika Net Profit <= 0 maka Custom=0 (cocok utk Custom max)

//================== STRUCT & GLOBAL ==================
struct SLayerParams
  {
   bool                  enabled;
   string                tag;
   bool                  reverse;
   int                   streakCount;
   ENUM_STREAK_CALC_MODE calcMode;
   double                retracePercent;
   int                   maxConsecutive;
   bool                  useStaticLot;
   double                staticLot;
   double                riskPercent;
   bool                  useStaticSL;
   double                staticSL_ATR;
   double                rrr;
   bool                  useBreakeven;
   double                beTriggerR;
   double                beLockR;
   bool                  useTrailing;
   double                trailStartR;
   double                trailDistR;
   int                   limitExpireBars;
   bool                  useMaxHold;
   int                   maxHoldBars;
   bool                  maxHoldOnlyLosing;
  };

SLayerParams g_layers[2];
int          g_consecutive[2];
int          g_lastSignal[2];
int          g_lastWaveDir[2];
ulong        g_lastCountedOrder[2];
datetime     g_lastEntryBarTime[2];

// Indicator handles (semua built-in MT5)
int          g_atrHandle   = INVALID_HANDLE;
int          g_stAtrHandle = INVALID_HANDLE;
int          g_emaHandle   = INVALID_HANDLE;

// Cache SuperTrend (hindari hitung ulang di MTF)
datetime     g_stCachedBarTime = 0;
int          g_stCachedDir     = 0;

datetime     g_lastBarTime = 0;

// Daily P/L Limit state (ter-cache)
datetime     g_dayStartTime      = 0;
double       g_dayStartBalance   = 0.0;
double       g_dayStartFloating  = 0.0;
double       g_todayRealizedPL   = 0.0;
bool         g_dailyLimitReached = false;
bool         g_realizedDirty     = true;
int          g_lastPosTotal      = -1;

// Retry cooldown anti-spam
datetime     g_lastCloseRetryTime     = 0;
datetime     g_lastMaxHoldRetryTime   = 0;
datetime     g_lastCleanupRetryTime   = 0;
bool         g_hasPendingMaxHoldClose = false;
bool         g_hasPendingOrderCleanup = false;

const double TRAIL_MIN_STEP_R         = 0.02;
const int    CLOSE_RETRY_COOLDOWN_SEC = 3;
const int    ST_WARMUP_BARS           = 200;

//+------------------------------------------------------------------+
//| Isi parameter satu layer                                         |
//+------------------------------------------------------------------+
void SetLayer(int idx, string tag, bool enabled, bool reverse, int streakCount, ENUM_STREAK_CALC_MODE calcMode,
              double retracePercent, int maxConsecutive, bool useStaticLot, double staticLot, double riskPercent,
              bool useStaticSL, double staticSL_ATR, double rrr,
              bool useBreakeven, double beTriggerR, double beLockR,
              bool useTrailing, double trailStartR, double trailDistR,
              int limitExpireBars, bool useMaxHold, int maxHoldBars, bool maxHoldOnlyLosing)
  {
   g_layers[idx].enabled           = enabled;
   g_layers[idx].tag               = tag;
   g_layers[idx].reverse           = reverse;
   g_layers[idx].streakCount       = streakCount;
   g_layers[idx].calcMode          = calcMode;
   g_layers[idx].retracePercent    = retracePercent;
   g_layers[idx].maxConsecutive    = maxConsecutive;
   g_layers[idx].useStaticLot      = useStaticLot;
   g_layers[idx].staticLot         = staticLot;
   g_layers[idx].riskPercent       = riskPercent;
   g_layers[idx].useStaticSL       = useStaticSL;
   g_layers[idx].staticSL_ATR      = staticSL_ATR;
   g_layers[idx].rrr               = rrr;
   g_layers[idx].useBreakeven      = useBreakeven;
   g_layers[idx].beTriggerR        = beTriggerR;
   g_layers[idx].beLockR           = beLockR;
   g_layers[idx].useTrailing       = useTrailing;
   g_layers[idx].trailStartR       = trailStartR;
   g_layers[idx].trailDistR        = trailDistR;
   g_layers[idx].limitExpireBars   = limitExpireBars;
   g_layers[idx].useMaxHold        = useMaxHold;
   g_layers[idx].maxHoldBars       = maxHoldBars;
   g_layers[idx].maxHoldOnlyLosing = maxHoldOnlyLosing;

   if(enabled && useTrailing && rrr > 0.0 && trailDistR >= rrr)
      Print("INFO ", tag, ": TrailDistR (", DoubleToString(trailDistR, 2), ") >= RRR (", DoubleToString(rrr, 2),
            "). Trailing hanya mempersempit SL dan tidak mengunci profit sebelum TP tersentuh.");
  }

//+------------------------------------------------------------------+
//| Validasi input                                                   |
//+------------------------------------------------------------------+
bool ValidateInputs()
  {
   if(ATR_Period < 2)
     {
      Print("ERROR: ATR_Period minimal 2.");
      return false;
     }
   if(UseStreakATRFilter && (MinStreakATR < 0.0 || MaxStreakATR <= 0.0 || MinStreakATR > MaxStreakATR))
     {
      Print("ERROR: Rentang MinStreakATR / MaxStreakATR tidak valid.");
      return false;
     }
   if(UseCandleQualityFilter && (MaxAdverseWickRatio < 0.0 || MaxAdverseWickRatio > 1.0))
     {
      Print("ERROR: MaxAdverseWickRatio harus di antara 0.0 dan 1.0.");
      return false;
     }
   if(UseSuperTrend && (ST_Period < 2 || ST_Multiplier <= 0.0))
     {
      Print("ERROR: ST_Period minimal 2 dan ST_Multiplier harus > 0.");
      return false;
     }
   if(UseAntiOverextended && (EMA_Period < 2 || MaxDistEMA_ATR <= 0.0))
     {
      Print("ERROR: EMA_Period minimal 2 dan MaxDistEMA_ATR harus > 0.");
      return false;
     }
   if(UseEfficiencyFilter && (ER_Period < 2 || MinER < 0.0 || MinER > 1.0))
     {
      Print("ERROR: ER_Period minimal 2 dan MinER harus di antara 0.0 dan 1.0.");
      return false;
     }
   if(MaxTotalOpenPositions < 1 || CooldownBars < 0)
     {
      Print("ERROR: MaxTotalOpenPositions minimal 1 dan CooldownBars >= 0.");
      return false;
     }

   for(int i = 0; i < 2; i++)
     {
      if(!g_layers[i].enabled) continue;
      string t = g_layers[i].tag;

      if(g_layers[i].streakCount < 1 || g_layers[i].maxConsecutive < 1)
        {
         Print("ERROR ", t, ": StreakCount & MaxConsecutiveTrades minimal 1.");
         return false;
        }
      if(g_layers[i].useStaticSL && g_layers[i].staticSL_ATR <= 0.0)
        {
         Print("ERROR ", t, ": StaticSL_ATR harus > 0.");
         return false;
        }
      if(g_layers[i].useBreakeven && g_layers[i].beTriggerR <= 0.0)
        {
         Print("ERROR ", t, ": BE_TriggerR harus > 0.");
         return false;
        }
      if(g_layers[i].useMaxHold && g_layers[i].maxHoldBars < 1)
        {
         Print("ERROR ", t, ": MaxHoldBars minimal 1.");
         return false;
        }
      if(i == 1)
        {
         if(g_layers[i].limitExpireBars < 1 || g_layers[i].retracePercent <= 0.0)
           {
            Print("ERROR L2: LimitExpireBars minimal 1 dan RetracePercent > 0.");
            return false;
           }
         if(!g_layers[i].reverse && !g_layers[i].useStaticSL && g_layers[i].retracePercent >= 100.0)
           {
            Print("ERROR L2: RetracePercent harus < 100 pada mode normal & Dynamic SL.");
            return false;
           }
        }
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Release semua indicator handle                                   |
//+------------------------------------------------------------------+
void ReleaseHandles()
  {
   if(g_atrHandle != INVALID_HANDLE)   { IndicatorRelease(g_atrHandle);   g_atrHandle   = INVALID_HANDLE; }
   if(g_stAtrHandle != INVALID_HANDLE) { IndicatorRelease(g_stAtrHandle); g_stAtrHandle = INVALID_HANDLE; }
   if(g_emaHandle != INVALID_HANDLE)   { IndicatorRelease(g_emaHandle);   g_emaHandle   = INVALID_HANDLE; }
  }

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
  {
   for(int i = 0; i < 2; i++)
     {
      g_consecutive[i]      = 0;
      g_lastSignal[i]       = 0;
      g_lastWaveDir[i]      = 0;
      g_lastCountedOrder[i] = 0;
      g_lastEntryBarTime[i] = 0;
     }

   g_atrHandle              = INVALID_HANDLE;
   g_stAtrHandle            = INVALID_HANDLE;
   g_emaHandle              = INVALID_HANDLE;
   g_stCachedBarTime        = 0;
   g_stCachedDir            = 0;
   g_lastBarTime            = 0;
   g_dayStartTime           = 0;
   g_dayStartBalance        = 0.0;
   g_dayStartFloating       = 0.0;
   g_todayRealizedPL        = 0.0;
   g_dailyLimitReached      = false;
   g_realizedDirty          = true;
   g_lastPosTotal           = -1;
   g_lastCloseRetryTime     = 0;
   g_lastMaxHoldRetryTime   = 0;
   g_lastCleanupRetryTime   = 0;
   g_hasPendingMaxHoldClose = false;
   g_hasPendingOrderCleanup = false;

   SetLayer(0, "L1", L1_UseLayer, L1_ReverseMode, L1_StreakCount, L1_StreakCalcMode,
            0.0, L1_MaxConsecutiveTrades, L1_UseStaticLot, L1_StaticLotSize, L1_RiskPercentPerTrade,
            L1_UseStaticSL, L1_StaticSL_ATR, L1_RRR,
            L1_UseBreakeven, L1_BE_TriggerR, L1_BE_LockR,
            L1_UseTrailingStop, L1_TrailStartR, L1_TrailDistR,
            0, L1_UseMaxHoldBars, L1_MaxHoldBars, L1_MaxHoldOnlyLosing);

   SetLayer(1, "L2", L2_UseLayer, L2_ReverseMode, L2_StreakCount, L2_StreakCalcMode,
            L2_RetracePercent, L2_MaxConsecutiveTrades, L2_UseStaticLot, L2_StaticLotSize, L2_RiskPercentPerTrade,
            L2_UseStaticSL, L2_StaticSL_ATR, L2_RRR,
            L2_UseBreakeven, L2_BE_TriggerR, L2_BE_LockR,
            L2_UseTrailingStop, L2_TrailStartR, L2_TrailDistR,
            L2_LimitExpireBars, L2_UseMaxHoldBars, L2_MaxHoldBars, L2_MaxHoldOnlyLosing);

   if(!ValidateInputs())
      return(INIT_PARAMETERS_INCORRECT);

   if((ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
      Print("WARNING: Akun bukan tipe Hedging. Tracking multi-layer, BE, Trailing, dan MaxHold paling akurat pada akun Hedging.");

   // Global ATR (selalu aktif untuk normalisasi adaptif)
   g_atrHandle = iATR(_Symbol, _Period, ATR_Period);
   if(g_atrHandle == INVALID_HANDLE)
     {
      Print("ERROR: Gagal membuat handle iATR global.");
      return(INIT_FAILED);
     }

   if(UseSuperTrend)
     {
      g_stAtrHandle = iATR(_Symbol, ST_Timeframe, ST_Period);
      if(g_stAtrHandle == INVALID_HANDLE)
        {
         Print("ERROR: Gagal membuat handle iATR SuperTrend.");
         ReleaseHandles();
         return(INIT_FAILED);
        }
     }

   if(UseAntiOverextended)
     {
      g_emaHandle = iMA(_Symbol, _Period, EMA_Period, 0, MODE_EMA, PRICE_CLOSE);
      if(g_emaHandle == INVALID_HANDLE)
        {
         Print("ERROR: Gagal membuat handle iMA (EMA).");
         ReleaseHandles();
         return(INIT_FAILED);
        }
     }

   trade.SetExpertMagicNumber(MagicNumber);
   SetAutoFillingType();

   Print("EA V7.00 Lean Hybrid Initialized. Symbol=", _Symbol, " Period=", EnumToString(_Period));
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ReleaseHandles();
  }

//+------------------------------------------------------------------+
//| Helper Indikator (ATR, EMA, SuperTrend Built-In, Kaufman ER)     |
//+------------------------------------------------------------------+
double GetATR(int shift)
  {
   if(g_atrHandle == INVALID_HANDLE || shift < 0) return 0.0;
   double buf[1];
   if(CopyBuffer(g_atrHandle, 0, shift, 1, buf) != 1) return 0.0;
   return buf[0];
  }

double GetEMA(int shift)
  {
   if(g_emaHandle == INVALID_HANDLE || shift < 0) return 0.0;
   double buf[1];
   if(CopyBuffer(g_emaHandle, 0, shift, 1, buf) != 1) return 0.0;
   return buf[0];
  }

bool GetSuperTrendDir(int &stDir)
  {
   stDir = 0;
   if(g_stAtrHandle == INVALID_HANDLE) return false;

   // Cek cache berdasarkan bar close terbaru pada ST_Timeframe
   datetime closedTime = iTime(_Symbol, ST_Timeframe, 1);
   if(closedTime <= 0) return false;
   if(closedTime == g_stCachedBarTime && g_stCachedDir != 0)
     {
      stDir = g_stCachedDir;
      return true;
     }

   int calc  = BarsCalculated(g_stAtrHandle);
   int avail = iBars(_Symbol, ST_Timeframe);
   int count = MathMin(ST_WARMUP_BARS, MathMin(calc, avail - 1));
   if(count < ST_Period + 2) return false;

   MqlRates rates[];
   double   atrBuf[];
   ArraySetAsSeries(rates, false);
   ArraySetAsSeries(atrBuf, false);

   if(CopyRates(_Symbol, ST_Timeframe, 1, count, rates) != count) return false;
   if(CopyBuffer(g_stAtrHandle, 0, 1, count, atrBuf) != count)    return false;

   double finalUpper = 0.0;
   double finalLower = 0.0;
   int    dir        = 0;

   for(int k = 0; k < count; k++)
     {
      if(atrBuf[k] <= 0.0 || atrBuf[k] == EMPTY_VALUE) continue;

      double hl2        = (rates[k].high + rates[k].low) * 0.5;
      double basicUpper = hl2 + ST_Multiplier * atrBuf[k];
      double basicLower = hl2 - ST_Multiplier * atrBuf[k];

      if(dir == 0)
        {
         finalUpper = basicUpper;
         finalLower = basicLower;
         dir        = (rates[k].close >= hl2) ? 1 : -1;
        }
      else
        {
         double prevClose = rates[k - 1].close;

         if(basicUpper < finalUpper || prevClose > finalUpper)
            finalUpper = basicUpper;

         if(basicLower > finalLower || prevClose < finalLower)
            finalLower = basicLower;

         if(dir == 1 && rates[k].close < finalLower)
            dir = -1;
         else if(dir == -1 && rates[k].close > finalUpper)
            dir = 1;
        }
     }

   if(dir == 0) return false;

   g_stCachedBarTime = closedTime;
   g_stCachedDir     = dir;
   stDir             = dir;
   return true;
  }

double GetKaufmanER(int period)
  {
   if(period < 2 || iBars(_Symbol, _Period) < period + 2) return 0.0;

   double closeBuf[];
   ArraySetAsSeries(closeBuf, true);
   if(CopyClose(_Symbol, _Period, 1, period + 1, closeBuf) != period + 1)
      return 0.0;

   double direction  = MathAbs(closeBuf[0] - closeBuf[period]);
   double volatility = 0.0;
   for(int i = 0; i < period; i++)
      volatility += MathAbs(closeBuf[i] - closeBuf[i + 1]);

   if(volatility <= 0.0) return 0.0;
   return (direction / volatility);
  }

//+------------------------------------------------------------------+
//| GlobalVariable key helper (persisten baseline harian di live)    |
//+------------------------------------------------------------------+
string MakeGVKey(string suffix)
  {
   return "EAV70_" + _Symbol + "_" + IntegerToString(MagicNumber) + "_" + suffix;
  }

//+------------------------------------------------------------------+
//| Daily Profit & Loss Limit (Cached & Overnight-Safe)              |
//+------------------------------------------------------------------+
double GetTodayRealizedPL(datetime dayStart)
  {
   if(!HistorySelect(dayStart, TimeCurrent() + 60)) return 0.0;

   double totalPL    = 0.0;
   int    totalDeals = HistoryDealsTotal();
   for(int i = 0; i < totalDeals; i++)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0) continue;
      if((int)HistoryDealGetInteger(dealTicket, DEAL_MAGIC) != MagicNumber) continue;
      if(HistoryDealGetString(dealTicket, DEAL_SYMBOL) != _Symbol) continue;

      ENUM_DEAL_TYPE dType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(dealTicket, DEAL_TYPE);
      if(dType != DEAL_TYPE_BUY && dType != DEAL_TYPE_SELL) continue;

      totalPL += HistoryDealGetDouble(dealTicket, DEAL_PROFIT)
               + HistoryDealGetDouble(dealTicket, DEAL_SWAP)
               + HistoryDealGetDouble(dealTicket, DEAL_COMMISSION)
               + HistoryDealGetDouble(dealTicket, DEAL_FEE);
     }
   return totalPL;
  }

double GetFloatingPL()
  {
   double floating = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if((int)PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

      floating += PositionGetDouble(POSITION_PROFIT)
                + PositionGetDouble(POSITION_SWAP);
     }
   return floating;
  }

bool CheckDailyLimit()
  {
   if(!UseDailyProfitLossLimit) return false;

   datetime now      = TimeCurrent();
   datetime dayStart = now - (now % 86400);

   if(dayStart != g_dayStartTime)
     {
      bool isGenuineRollover = (g_dayStartTime != 0);
      g_dayStartTime         = dayStart;
      g_dailyLimitReached    = false;
      g_lastCloseRetryTime   = 0;

      g_todayRealizedPL = GetTodayRealizedPL(dayStart);
      g_realizedDirty   = false;
      g_lastPosTotal    = PositionsTotal();

      g_dayStartBalance = AccountInfoDouble(ACCOUNT_BALANCE) - g_todayRealizedPL;
      if(g_dayStartBalance <= 0.0)
         g_dayStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);

      string kDay   = MakeGVKey("DT");
      string kFloat = MakeGVKey("DF");
      bool   isTest = (bool)MQLInfoInteger(MQL_TESTER);

      if(isGenuineRollover)
        {
         g_dayStartFloating = GetFloatingPL();
         if(!isTest)
           {
            GlobalVariableSet(kDay, (double)dayStart);
            GlobalVariableSet(kFloat, g_dayStartFloating);
           }
        }
      else
        {
         if(!isTest && GlobalVariableCheck(kDay) && (datetime)GlobalVariableGet(kDay) == dayStart && GlobalVariableCheck(kFloat))
            g_dayStartFloating = GlobalVariableGet(kFloat);
         else if((now - dayStart) < 60)
           {
            g_dayStartFloating = GetFloatingPL();
            if(!isTest)
              {
               GlobalVariableSet(kDay, (double)dayStart);
               GlobalVariableSet(kFloat, g_dayStartFloating);
              }
           }
         else
            g_dayStartFloating = 0.0;
        }
     }

   if(g_dailyLimitReached)
     {
      if(CloseAllOnDailyLimitHit) CloseAllMyPositionsAndOrders();
      else                        CancelAllMyPendingOrders();
      return true;
     }

   int curPosTotal = PositionsTotal();
   if(curPosTotal != g_lastPosTotal)
     {
      g_lastPosTotal  = curPosTotal;
      g_realizedDirty = true;
     }
   if(g_realizedDirty)
     {
      g_todayRealizedPL = GetTodayRealizedPL(dayStart);
      g_realizedDirty   = false;
     }

   double baseBalance = g_dayStartBalance + (IncludeFloatingInDailyPL ? g_dayStartFloating : 0.0);
   if(baseBalance <= 0.0) baseBalance = g_dayStartBalance;
   if(baseBalance <= 0.0) return false;

   double totalPL = g_todayRealizedPL;
   if(IncludeFloatingInDailyPL)
      totalPL += (GetFloatingPL() - g_dayStartFloating);

   double pctPL = (totalPL / baseBalance) * 100.0;

   if(DailyProfitTargetPercent > 0.0 && pctPL >= DailyProfitTargetPercent)
     {
      g_dailyLimitReached  = true;
      g_lastCloseRetryTime = 0;
      Print("TARGET PROFIT HARIAN TERCAPAI: +", DoubleToString(pctPL, 2), "%. Stop entry hari ini.");
      if(CloseAllOnDailyLimitHit) CloseAllMyPositionsAndOrders();
      else                        CancelAllMyPendingOrders();
      return true;
     }

   double maxLossLimit = -MathAbs(DailyMaxLossPercent);
   if(DailyMaxLossPercent > 0.0 && pctPL <= maxLossLimit)
     {
      g_dailyLimitReached  = true;
      g_lastCloseRetryTime = 0;
      Print("BATAS LOSS HARIAN TERCAPAI: ", DoubleToString(pctPL, 2), "%. Stop entry hari ini.");
      if(CloseAllOnDailyLimitHit) CloseAllMyPositionsAndOrders();
      else                        CancelAllMyPendingOrders();
      return true;
     }

   return false;
  }

//+------------------------------------------------------------------+
//| Comment helpers: format "TAG|R"                                  |
//+------------------------------------------------------------------+
bool ParseComment(string cmt, string &layerTag, double &R)
  {
   string parts[];
   int n = StringSplit(cmt, '|', parts);
   if(n < 2) return false;
   layerTag = parts[0];
   R        = StringToDouble(parts[1]);
   return true;
  }

int TagToIndex(string tag)
  {
   if(tag == "L1") return 0;
   if(tag == "L2") return 1;
   return -1;
  }

//+------------------------------------------------------------------+
//| Evaluasi Streak & Kualitas Price Action                          |
//+------------------------------------------------------------------+
int EvaluateStreak(int count)
  {
   if(count < 1 || iBars(_Symbol, _Period) < count + 1) return 0;

   bool allGreen = true, allRed = true;
   for(int i = 1; i <= count; i++)
     {
      double o = iOpen(_Symbol, _Period, i);
      double c = iClose(_Symbol, _Period, i);
      if(o <= 0.0 || c <= 0.0) return 0;
      if(c <= o) allGreen = false;
      if(c >= o) allRed   = false;
     }
   if(allGreen) return 1;
   if(allRed)   return -1;
   return 0;
  }

bool PassCandleQuality(int count, bool streakUp)
  {
   double c1 = iClose(_Symbol, _Period, 1);
   double h1 = iHigh(_Symbol, _Period, 1);
   double l1 = iLow(_Symbol, _Period, 1);
   double range1 = h1 - l1;
   if(range1 <= 0.0) return false;

   // 1. Jika streak >= 2, Close candle terakhir harus menembus High/Low candle sebelumnya (bukan inside bar)
   if(count >= 2)
     {
      if(streakUp && c1 <= iHigh(_Symbol, _Period, 2)) return false;
      if(!streakUp && c1 >= iLow(_Symbol, _Period, 2)) return false;
     }

   // 2. Sumbu penolakan (adverse wick) tidak boleh melampaui MaxAdverseWickRatio
   double adverseWick = streakUp ? (h1 - c1) : (c1 - l1);
   if((adverseWick / range1) > MaxAdverseWickRatio) return false;

   return true;
  }

void GetStreakData(int count, double &openFirst, double &closeLast, double &highMax, double &lowMin)
  {
   openFirst = iOpen(_Symbol, _Period, count);
   closeLast = iClose(_Symbol, _Period, 1);
   highMax   = iHigh(_Symbol, _Period, 1);
   lowMin    = iLow(_Symbol, _Period, 1);
   for(int i = 2; i <= count; i++)
     {
      double h = iHigh(_Symbol, _Period, i); if(h > highMax) highMax = h;
      double l = iLow(_Symbol, _Period, i);  if(l < lowMin)  lowMin  = l;
     }
  }

double GetStreakRange(ENUM_STREAK_CALC_MODE mode, double openFirst, double closeLast, double highMax, double lowMin)
  {
   if(mode == STREAK_CALC_OPEN_CLOSE) return MathAbs(closeLast - openFirst);
   return (highMax - lowMin);
  }

//+------------------------------------------------------------------+
//| OnTick                                                           |
//+------------------------------------------------------------------+
void OnTick()
  {
   // 1. Cek batas harian (ringan, realized di-cache)
   bool dailyBlocked = CheckDailyLimit();

   // 2. Manajemen posisi aktif TETAP berjalan meskipun daily limit aktif
   ManagePositionsOnTick();
   if(UseWeekendClose) CheckWeekendClose();
   if(g_hasPendingMaxHoldClose) ManageMaxHoldBars();
   if(g_hasPendingOrderCleanup) CleanupExpiredPendingOrders();

   // 3. Evaluasi sinyal hanya saat candle baru terbuka
   datetime curBar = iTime(_Symbol, _Period, 0);
   if(curBar <= 0 || curBar == g_lastBarTime) return;
   g_lastBarTime = curBar;

   g_realizedDirty        = true;
   g_lastMaxHoldRetryTime = 0;
   g_lastCleanupRetryTime = 0;
   ManageMaxHoldBars();
   CleanupExpiredPendingOrders();

   if(dailyBlocked) return;

   // 4. Hitung indikator global 1x per bar
   double atrNow = GetATR(1);
   if(atrNow <= 0.0) return;

   bool   stValid = false;
   int    stDir   = 0;
   if(UseSuperTrend)
      stValid = GetSuperTrendDir(stDir);

   double emaVal = 0.0;
   int    emaDir = 0;
   if(UseAntiOverextended)
     {
      emaVal = GetEMA(1);
      double c1 = iClose(_Symbol, _Period, 1);
      if(emaVal > 0.0 && c1 > 0.0)
        {
         if(c1 > emaVal)      emaDir = 1;
         else if(c1 < emaVal) emaDir = -1;
        }
     }

   // 5. Sinkronisasi reset kuota gelombang (sebelum filter global agar selalu konsisten)
   if(UseSuperTrend)
     {
      if(stValid)
        {
         for(int i = 0; i < 2; i++)
           {
            if(!g_layers[i].enabled) continue;
            if(stDir != g_lastWaveDir[i])
              {
               g_consecutive[i] = 0;
               g_lastWaveDir[i] = stDir;
               if(i == 1) CancelPendingForLayer(g_layers[i].tag);
              }
           }
        }
     }
   else if(UseAntiOverextended)
     {
      if(emaDir != 0)
        {
         for(int i = 0; i < 2; i++)
           {
            if(!g_layers[i].enabled) continue;
            if(emaDir != g_lastWaveDir[i])
              {
               g_consecutive[i] = 0;
               g_lastWaveDir[i] = emaDir;
               if(i == 1) CancelPendingForLayer(g_layers[i].tag);
              }
           }
        }
     }
   else
     {
      for(int i = 0; i < 2; i++)
        {
         if(!g_layers[i].enabled) continue;
         int sig = EvaluateStreak(g_layers[i].streakCount);
         if(sig == 0)
           {
            g_consecutive[i] = 0;
            g_lastSignal[i]  = 0;
           }
         else if(sig != g_lastSignal[i])
           {
            g_consecutive[i] = 0;
            g_lastSignal[i]  = sig;
           }
        }
     }

   // 6. Gerbang Filter Global
   if(UseDayFilter && !IsDayAllowed()) return;
   if(UseSessionFilter && !IsSessionAllowed()) return;
   if(UseSpreadFilter && IsSpreadHigh(atrNow)) return;
   if(UseWeekendClose && BlockNewTradeAfterWeekendClose && IsPastWeekendCloseHour()) return;
   if(UseSuperTrend && !stValid) return;
   if(UseAntiOverextended && emaVal <= 0.0) return;

   // Filter Anti-Sideways (Kaufman ER)
   if(UseEfficiencyFilter)
     {
      double er = GetKaufmanER(ER_Period);
      if(er < MinER) return;
     }

   // 7. Proses sinyal untuk Layer 1 (Market) dan Layer 2 (Pending Limit)
   for(int i = 0; i < 2; i++)
     {
      if(g_layers[i].enabled)
         ProcessLayerSignal(i, curBar, atrNow, stDir, emaVal);
     }
  }

//+------------------------------------------------------------------+
//| Proses sinyal + eksekusi per layer                               |
//+------------------------------------------------------------------+
void ProcessLayerSignal(int layerIdx, datetime barTime, double atrNow, int stDir, double emaVal)
  {
   int signal = EvaluateStreak(g_layers[layerIdx].streakCount);
   if(signal == 0) return;

   bool streakUp = (signal == 1);
   bool isBuy    = g_layers[layerIdx].reverse ? !streakUp : streakUp;

   // 1. Cek Arah SuperTrend (jika aktif)
   if(UseSuperTrend)
     {
      if(stDir == 1  && !isBuy) return;
      if(stDir == -1 &&  isBuy) return;
     }

   // 2. Cek Anti-Pucuk EMA (dan arah tren EMA jika SuperTrend OFF)
   if(UseAntiOverextended)
     {
      double c1      = iClose(_Symbol, _Period, 1);
      double distEMA = (c1 - emaVal) / atrNow;

      if(UseSuperTrend)
        {
         // Mode Hybrid: EMA murni sebagai pengaman anti-pucuk (tidak bentrok dengan SuperTrend)
         if(isBuy  && distEMA >  MaxDistEMA_ATR) return;
         if(!isBuy && distEMA < -MaxDistEMA_ATR) return;
        }
      else
        {
         // Mode EMA Trend + Anti-Pucuk
         if(isBuy  && (c1 <= emaVal || distEMA > MaxDistEMA_ATR))  return;
         if(!isBuy && (c1 >= emaVal || -distEMA > MaxDistEMA_ATR)) return;
        }
     }

   // 3. Cek Kuota Gelombang & Cooldown per layer
   if(g_consecutive[layerIdx] >= g_layers[layerIdx].maxConsecutive) return;

   if(CooldownBars > 0 && g_lastEntryBarTime[layerIdx] > 0)
     {
      int barsSince = iBarShift(_Symbol, _Period, g_lastEntryBarTime[layerIdx], false);
      if(barsSince >= 0 && barsSince <= CooldownBars) return;
     }

   // 4. Cek Batas Total Posisi (termasuk pending, kecualikan pending milik layer ini yang akan diganti)
   int ownPending     = (layerIdx == 1) ? CountPendingForLayer(g_layers[layerIdx].tag) : 0;
   int activeExposure = CountMyPositions() + CountMyPendingOrders() - ownPending;
   if(activeExposure >= MaxTotalOpenPositions) return;

   // 5. Cek Kualitas Candle Streak (Break ekstrem candle sebelumnya + Anti-Wick)
   if(UseCandleQualityFilter && !PassCandleQuality(g_layers[layerIdx].streakCount, streakUp))
      return;

   double openFirst, closeLast, highMax, lowMin;
   GetStreakData(g_layers[layerIdx].streakCount, openFirst, closeLast, highMax, lowMin);

   double range = GetStreakRange(g_layers[layerIdx].calcMode, openFirst, closeLast, highMax, lowMin);
   if(range <= 0.0) return;

   // 6. Cek Filter Panjang Streak Adaptif (memakai ATR tepat sebelum streak dimulai)
   if(UseStreakATRFilter)
     {
      double atrBase = GetATR(g_layers[layerIdx].streakCount + 1);
      if(atrBase <= 0.0) atrBase = atrNow;
      double ratio = range / atrBase;
      if(ratio < MinStreakATR || ratio > MaxStreakATR) return;
     }

   double point     = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double ask       = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid       = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double stopLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   if(point <= 0.0 || ask <= 0.0 || bid <= 0.0) return;

   double minStep = MathMax(tickSize, point);
   double minStop = (stopLevel > 0.0) ? stopLevel : minStep;
   double eps     = point * 0.01;

   // 7. Hitung Harga Entry
   double entry;
   double frac = g_layers[layerIdx].retracePercent / 100.0;
   if(layerIdx == 0)
     {
      entry = isBuy ? ask : bid;
     }
   else
     {
      double hi = (g_layers[layerIdx].calcMode == STREAK_CALC_OPEN_CLOSE) ? closeLast : highMax;
      double lo = (g_layers[layerIdx].calcMode == STREAK_CALC_OPEN_CLOSE) ? closeLast : lowMin;
      if(!g_layers[layerIdx].reverse)
         entry = streakUp ? (hi - range * frac) : (lo + range * frac);
      else
         entry = streakUp ? (hi + range * frac) : (lo - range * frac);
     }

   // 8. Hitung Stop Loss Adaptif (Buffer ATR + Floor MinSL_ATR)
   double R;
   if(g_layers[layerIdx].useStaticSL)
     {
      R = g_layers[layerIdx].staticSL_ATR * atrNow;
     }
   else
     {
      double dist = 0.0;
      if(!g_layers[layerIdx].reverse)
        {
         double anchor = (g_layers[layerIdx].calcMode == STREAK_CALC_OPEN_CLOSE)
                       ? openFirst
                       : (streakUp ? lowMin : highMax);
         dist = streakUp ? (entry - anchor) : (anchor - entry);
        }
      else
        {
         dist = (layerIdx == 0 || frac >= 1.0) ? range : (range * (1.0 - frac));
        }
      if(dist <= 0.0) return;
      R = dist + (SL_BufferATR * atrNow);
     }

   double minSLDist = MinSL_ATR * atrNow;
   if(R < minSLDist) R = minSLDist;
   if(R <= 0.0) return;

   double enN   = NormalizePrice(entry);
   double slN   = NormalizePrice(isBuy ? (enN - R) : (enN + R));
   double R_eff = MathAbs(enN - slN);
   if(R_eff <= 0.0 || slN <= 0.0) return;

   // 9. Hitung Take Profit
   double tpN = 0.0;
   if(g_layers[layerIdx].rrr > 0.0)
     {
      tpN = NormalizePrice(isBuy ? (enN + R_eff * g_layers[layerIdx].rrr)
                                 : (enN - R_eff * g_layers[layerIdx].rrr));
      if(tpN <= 0.0) return;
     }

   // 10. Validasi StopLevel & Sisi Pasar (setelah normalisasi harga)
   if(layerIdx == 0)
     {
      if(isBuy)
        {
         if((bid - slN) + eps < minStop) return;
         if(tpN > 0.0 && ((tpN - bid) + eps < minStop || tpN <= enN)) return;
        }
      else
        {
         if((slN - ask) + eps < minStop) return;
         if(tpN > 0.0 && ((ask - tpN) + eps < minStop || tpN >= enN)) return;
        }
     }
   else
     {
      if(isBuy)
        {
         if((ask - enN) + eps < minStop) return;
         if((enN - slN) + eps < minStop) return;
         if(tpN > 0.0 && (tpN - enN) + eps < minStop) return;
        }
      else
        {
         if((enN - bid) + eps < minStop) return;
         if((slN - enN) + eps < minStop) return;
         if(tpN > 0.0 && (enN - tpN) + eps < minStop) return;
        }
     }

   // 11. Hitung Lot + Proteksi Free Margin
   double lot;
   if(g_layers[layerIdx].useStaticLot)
      lot = NormalizeLot(g_layers[layerIdx].staticLot);
   else
      lot = CalculateDynamicLot(R_eff, g_layers[layerIdx].riskPercent, g_layers[layerIdx].staticLot);

   ENUM_ORDER_TYPE marginType = isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   lot = AdjustLotForMargin(marginType, lot, enN);
   if(lot <= 0.0)
     {
      Print("Warning ", g_layers[layerIdx].tag, ": Free margin tidak cukup.");
      return;
     }

   // 12. Cek Batas Total Risiko Terbuka (posisi yang sudah Breakeven dihitung 0% risiko)
   if(MaxTotalOpenRiskPercent > 0.0)
     {
      string excludeTag     = (layerIdx == 1) ? g_layers[layerIdx].tag : "";
      double currentRiskPct = CalculateOpenRiskPercent(excludeTag);
      double plannedRiskPct = EstimateOrderRiskPercent(R_eff, lot);
      if((currentRiskPct + plannedRiskPct) > (MaxTotalOpenRiskPercent + 0.05))
         return;
     }

   // 13. Batalkan pending lama HANYA setelah sinyal baru lolos semua filter
   if(layerIdx == 1)
      CancelPendingForLayer(g_layers[layerIdx].tag);

   string cmt = g_layers[layerIdx].tag + "|" + DoubleToString(R_eff, _Digits);
   bool   ok  = false;

   if(layerIdx == 0)
     {
      ok = isBuy ? trade.Buy(lot, _Symbol, 0.0, slN, tpN, cmt)
                 : trade.Sell(lot, _Symbol, 0.0, slN, tpN, cmt);
      if(ok) g_lastEntryBarTime[0] = barTime;
     }
   else
     {
      uint     expMode = (uint)SymbolInfoInteger(_Symbol, SYMBOL_EXPIRATION_MODE);
      datetime expr    = barTime + (g_layers[layerIdx].limitExpireBars * PeriodSeconds(_Period));

      if((expMode & SYMBOL_EXPIRATION_SPECIFIED) != 0 && expr > TimeCurrent())
        {
         ok = isBuy ? trade.BuyLimit(lot, enN, _Symbol, slN, tpN, ORDER_TIME_SPECIFIED, expr, cmt)
                    : trade.SellLimit(lot, enN, _Symbol, slN, tpN, ORDER_TIME_SPECIFIED, expr, cmt);

         if(!ok && trade.ResultRetcode() == TRADE_RETCODE_INVALID_EXPIRATION)
           {
            ok = isBuy ? trade.BuyLimit(lot, enN, _Symbol, slN, tpN, ORDER_TIME_GTC, 0, cmt)
                       : trade.SellLimit(lot, enN, _Symbol, slN, tpN, ORDER_TIME_GTC, 0, cmt);
           }
        }
      else
        {
         ok = isBuy ? trade.BuyLimit(lot, enN, _Symbol, slN, tpN, ORDER_TIME_GTC, 0, cmt)
                    : trade.SellLimit(lot, enN, _Symbol, slN, tpN, ORDER_TIME_GTC, 0, cmt);
        }
     }

   if(!ok)
      Print("Error ", g_layers[layerIdx].tag, " [", _Symbol, "]: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
  }

//+------------------------------------------------------------------+
//| OnTradeTransaction: hitung entry, cooldown & refresh P/L cache   |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if((int)HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != MagicNumber) return;
   if(HistoryDealGetString(trans.deal, DEAL_SYMBOL) != _Symbol) return;

   g_realizedDirty = true;

   if((ENUM_DEAL_ENTRY)HistoryDealGetInteger(trans.deal, DEAL_ENTRY) != DEAL_ENTRY_IN) return;

   ulong  orderTicket = (ulong)HistoryDealGetInteger(trans.deal, DEAL_ORDER);
   string layerTag;
   double rVal;

   bool parsed = ParseComment(HistoryDealGetString(trans.deal, DEAL_COMMENT), layerTag, rVal);
   if(!parsed && orderTicket > 0 && HistoryOrderSelect(orderTicket))
      parsed = ParseComment(HistoryOrderGetString(orderTicket, ORDER_COMMENT), layerTag, rVal);
   if(!parsed) return;

   int layerIdx = TagToIndex(layerTag);
   if(layerIdx < 0) return;

   if(orderTicket > 0 && orderTicket == g_lastCountedOrder[layerIdx]) return;
   g_lastCountedOrder[layerIdx] = orderTicket;

   g_consecutive[layerIdx]++;
   g_lastEntryBarTime[layerIdx] = iTime(_Symbol, _Period, 0);
  }

//+------------------------------------------------------------------+
//| Manajemen Posisi per Tick: Auto-Breakeven + Trailing Stop        |
//+------------------------------------------------------------------+
void ManagePositionsOnTick()
  {
   double point       = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double tickSize    = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double stopLevel   = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   double freezeLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL) * point;
   double bid         = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask         = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(point <= 0.0 || bid <= 0.0 || ask <= 0.0) return;

   double minStep = MathMax(tickSize, point);
   double minStop = (stopLevel > 0.0) ? stopLevel : minStep;
   double eps     = point * 0.01;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if((int)PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

      string layerTag; double R;
      if(!ParseComment(PositionGetString(POSITION_COMMENT), layerTag, R)) continue;
      int layerIdx = TagToIndex(layerTag);
      if(layerIdx < 0 || R <= 0.0) continue;

      bool useBE    = g_layers[layerIdx].useBreakeven;
      bool useTrail = g_layers[layerIdx].useTrailing;
      if(!useBE && !useTrail) continue;

      bool   isBuy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double curSL = PositionGetDouble(POSITION_SL);
      double curTP = PositionGetDouble(POSITION_TP);

      if(freezeLevel > 0.0)
        {
         if(isBuy)
           {
            if(curSL > 0.0 && (bid - curSL) < freezeLevel + eps) continue;
            if(curTP > 0.0 && (curTP - bid) < freezeLevel + eps) continue;
           }
         else
           {
            if(curSL > 0.0 && (curSL - ask) < freezeLevel + eps) continue;
            if(curTP > 0.0 && (ask - curTP) < freezeLevel + eps) continue;
           }
        }

      double profit   = isBuy ? (bid - entry) : (entry - ask);
      double targetSL = 0.0;

      // 1. Evaluasi Auto-Breakeven
      if(useBE && profit >= g_layers[layerIdx].beTriggerR * R)
        {
         double beSL = NormalizePrice(isBuy ? (entry + g_layers[layerIdx].beLockR * R)
                                            : (entry - g_layers[layerIdx].beLockR * R));
         if(beSL > 0.0)
           {
            if(isBuy)
              {
               if((curSL <= 0.0 || beSL > curSL + minStep * 0.5) && (bid - beSL) + eps >= minStop)
                  targetSL = beSL;
              }
            else
              {
               if((curSL <= 0.0 || beSL < curSL - minStep * 0.5) && (beSL - ask) + eps >= minStop)
                  targetSL = beSL;
              }
           }
        }

      // 2. Evaluasi Trailing Stop (ambil SL yang lebih protektif)
      if(useTrail && profit >= g_layers[layerIdx].trailStartR * R)
        {
         double trSL    = NormalizePrice(isBuy ? (bid - g_layers[layerIdx].trailDistR * R)
                                               : (ask + g_layers[layerIdx].trailDistR * R));
         double minGain = MathMax(TRAIL_MIN_STEP_R * R, minStep);

         if(trSL > 0.0)
           {
            if(isBuy)
              {
               bool betterCur = (curSL <= 0.0 || (trSL - curSL) + eps >= minGain);
               bool validStop = ((bid - trSL) + eps >= minStop);
               if(betterCur && validStop && (targetSL <= 0.0 || trSL > targetSL))
                  targetSL = trSL;
              }
            else
              {
               bool betterCur = (curSL <= 0.0 || (curSL - trSL) + eps >= minGain);
               bool validStop = ((trSL - ask) + eps >= minStop);
               if(betterCur && validStop && (targetSL <= 0.0 || trSL < targetSL))
                  targetSL = trSL;
              }
           }
        }

      // 3. Eksekusi maksimal 1x PositionModify per tick
      if(targetSL > 0.0 && (curSL <= 0.0 || MathAbs(targetSL - curSL) >= minStep * 0.5))
        {
         if(!trade.PositionModify(ticket, targetSL, curTP))
           {
            uint rc = trade.ResultRetcode();
            if(rc != TRADE_RETCODE_NO_CHANGES)
               Print("Warning Modify #", ticket, " retcode=", rc, " - ", trade.ResultRetcodeDescription());
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| Smart Max Hold Bars (opsi hanya tutup jika rugi/stagnan)         |
//+------------------------------------------------------------------+
void ManageMaxHoldBars()
  {
   datetime now = TimeCurrent();
   if(g_lastMaxHoldRetryTime > 0 && (now - g_lastMaxHoldRetryTime) < CLOSE_RETRY_COOLDOWN_SEC)
      return;

   bool anyFailed = false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if((int)PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

      string layerTag; double R;
      if(!ParseComment(PositionGetString(POSITION_COMMENT), layerTag, R)) continue;
      int layerIdx = TagToIndex(layerTag);
      if(layerIdx < 0) continue;

      if(!g_layers[layerIdx].useMaxHold || g_layers[layerIdx].maxHoldBars < 1) continue;

      datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
      int      barsOpen = iBarShift(_Symbol, _Period, openTime, false);
      if(barsOpen >= g_layers[layerIdx].maxHoldBars)
        {
         if(g_layers[layerIdx].maxHoldOnlyLosing)
           {
            double netPL = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
            if(netPL > 0.0) continue;
           }

         if(!trade.PositionClose(ticket))
           {
            anyFailed = true;
            Print("Warning MaxHold close #", ticket, " retcode=", trade.ResultRetcode());
           }
        }
     }

   g_hasPendingMaxHoldClose = anyFailed;
   g_lastMaxHoldRetryTime   = anyFailed ? now : 0;
  }

//+------------------------------------------------------------------+
//| Normalisasi Harga, Lot, Margin & Perhitungan Open Risk           |
//+------------------------------------------------------------------+
double NormalizePrice(double price)
  {
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize > 0.0)
      price = MathRound(price / tickSize) * tickSize;
   return NormalizeDouble(price, _Digits);
  }

int GetVolumeDigits(double step)
  {
   if(step <= 0.0) return 2;
   int    digits = 0;
   double s      = step;
   while(digits < 8 && MathAbs(s - MathRound(s)) > 1e-8)
     {
      s *= 10.0;
      digits++;
     }
   return digits;
  }

double NormalizeLot(double targetLot)
  {
   double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(MaxLotCap > 0.0 && MaxLotCap < maxLot)
      maxLot = MaxLotCap;

   int volDigits = GetVolumeDigits(stepLot);
   if(stepLot > 0.0)
      targetLot = MathFloor((targetLot / stepLot) + 1e-9) * stepLot;
   if(targetLot < minLot) targetLot = minLot;
   if(targetLot > maxLot) targetLot = maxLot;
   return NormalizeDouble(targetLot, volDigits);
  }

double GetRiskBaseEquity()
  {
   // Gunakan nilai terkecil antara Balance dan Equity agar lot otomatis mengerem saat drawdown
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq  = AccountInfoDouble(ACCOUNT_EQUITY);
   double base = MathMin(bal, eq);
   return (base > 0.0) ? base : bal;
  }

double GetTickValueLoss()
  {
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv <= 0.0) tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   return tv;
  }

double CalculateDynamicLot(double slPriceDist, double riskPercent, double fallbackLot)
  {
   double riskAmount = GetRiskBaseEquity() * (riskPercent / 100.0);
   double tickValue  = GetTickValueLoss();
   double tickSize   = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(riskAmount <= 0.0 || tickValue <= 0.0 || tickSize <= 0.0 || slPriceDist <= 0.0)
      return NormalizeLot(fallbackLot);

   double ticks  = slPriceDist / tickSize;
   double rawLot = riskAmount / (ticks * tickValue);
   return NormalizeLot(rawLot);
  }

double EstimateOrderRiskPercent(double slPriceDist, double lot)
  {
   double base      = GetRiskBaseEquity();
   double tickValue = GetTickValueLoss();
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(base <= 0.0 || tickValue <= 0.0 || tickSize <= 0.0 || slPriceDist <= 0.0 || lot <= 0.0)
      return 0.0;

   double riskMoney = (slPriceDist / tickSize) * tickValue * lot;
   return (riskMoney / base) * 100.0;
  }

double CalculateOpenRiskPercent(string excludePendingTag)
  {
   double base      = GetRiskBaseEquity();
   double tickValue = GetTickValueLoss();
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(base <= 0.0 || tickValue <= 0.0 || tickSize <= 0.0) return 0.0;

   double totalRiskMoney = 0.0;

   // Risiko posisi terbuka (posisi yang SL-nya sudah >= Breakeven bernilai 0)
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if((int)PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

      bool   isBuy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl    = PositionGetDouble(POSITION_SL);
      double vol   = PositionGetDouble(POSITION_VOLUME);

      if(sl > 0.0)
        {
         double slDist = isBuy ? (entry - sl) : (sl - entry);
         if(slDist > 0.0)
            totalRiskMoney += (slDist / tickSize) * tickValue * vol;
        }
      else
        {
         // Fallback konservatif bila posisi tidak memiliki SL
         totalRiskMoney += base * 0.01;
        }
     }

   // Risiko pending order aktif (kecuali pending layer yang sedang diganti)
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;

      if(excludePendingTag != "" && StringFind(OrderGetString(ORDER_COMMENT), excludePendingTag + "|") == 0)
         continue;

      ENUM_ORDER_TYPE oType = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool   isBuy = (oType == ORDER_TYPE_BUY_LIMIT || oType == ORDER_TYPE_BUY_STOP);
      double entry = OrderGetDouble(ORDER_PRICE_OPEN);
      double sl    = OrderGetDouble(ORDER_SL);
      double vol   = OrderGetDouble(ORDER_VOLUME_CURRENT);

      if(sl > 0.0)
        {
         double slDist = isBuy ? (entry - sl) : (sl - entry);
         if(slDist > 0.0)
            totalRiskMoney += (slDist / tickSize) * tickValue * vol;
        }
     }

   return (totalRiskMoney / base) * 100.0;
  }

double AdjustLotForMargin(ENUM_ORDER_TYPE orderType, double lot, double price)
  {
   double minLot     = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(freeMargin <= 0.0) return 0.0;

   double marginRequired = 0.0;
   if(!OrderCalcMargin(orderType, _Symbol, lot, price, marginRequired) || marginRequired <= 0.0)
      return lot;

   double usableMargin = freeMargin * 0.95;
   if(marginRequired <= usableMargin)
      return lot;

   double scaled = lot * (usableMargin / marginRequired);
   if(scaled < minLot) return 0.0;

   double adjLot = NormalizeLot(scaled);
   if(OrderCalcMargin(orderType, _Symbol, adjLot, price, marginRequired) && marginRequired > usableMargin)
      return 0.0;

   return adjLot;
  }

//+------------------------------------------------------------------+
//| Counter & Penghapusan Posisi / Pending                           |
//+------------------------------------------------------------------+
int CountMyPositions()
  {
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if((int)PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      count++;
     }
   return count;
  }

int CountMyPendingOrders()
  {
   int count = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      count++;
     }
   return count;
  }

int CountPendingForLayer(string layerTag)
  {
   int count = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      if(StringFind(OrderGetString(ORDER_COMMENT), layerTag + "|") == 0)
         count++;
     }
   return count;
  }

void CancelAllMyPendingOrders()
  {
   if(CountMyPendingOrders() == 0) return;
   datetime now = TimeCurrent();
   if(g_lastCloseRetryTime > 0 && (now - g_lastCloseRetryTime) < CLOSE_RETRY_COOLDOWN_SEC)
      return;

   bool anyFailed = false;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      if(!trade.OrderDelete(ticket))
         anyFailed = true;
     }
   g_lastCloseRetryTime = anyFailed ? now : 0;
  }

void CloseAllMyPositionsAndOrders()
  {
   if(CountMyPositions() == 0 && CountMyPendingOrders() == 0) return;
   datetime now = TimeCurrent();
   if(g_lastCloseRetryTime > 0 && (now - g_lastCloseRetryTime) < CLOSE_RETRY_COOLDOWN_SEC)
      return;

   bool anyFailed = false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if((int)PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(!trade.PositionClose(ticket))
         anyFailed = true;
     }

   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      if(!trade.OrderDelete(ticket))
         anyFailed = true;
     }
   g_lastCloseRetryTime = anyFailed ? now : 0;
  }

void CleanupExpiredPendingOrders()
  {
   datetime now = TimeCurrent();
   if(g_lastCleanupRetryTime > 0 && (now - g_lastCleanupRetryTime) < CLOSE_RETRY_COOLDOWN_SEC)
      return;

   bool anyFailed = false;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;

      ENUM_ORDER_TYPE_TIME timeType = (ENUM_ORDER_TYPE_TIME)OrderGetInteger(ORDER_TYPE_TIME);
      datetime             expr     = (datetime)OrderGetInteger(ORDER_TIME_EXPIRATION);

      bool expired = false;
      if(timeType == ORDER_TIME_SPECIFIED && expr > 0)
        {
         if(expr < now) expired = true;
        }
      else
        {
         string layerTag; double rVal;
         if(ParseComment(OrderGetString(ORDER_COMMENT), layerTag, rVal))
           {
            int layerIdx = TagToIndex(layerTag);
            if(layerIdx == 1)
              {
               datetime setupTime = (datetime)OrderGetInteger(ORDER_TIME_SETUP);
               int      barsOpen  = iBarShift(_Symbol, _Period, setupTime, false);
               if(barsOpen >= g_layers[1].limitExpireBars)
                  expired = true;
              }
           }
        }

      if(expired && !trade.OrderDelete(ticket))
         anyFailed = true;
     }

   g_hasPendingOrderCleanup = anyFailed;
   g_lastCleanupRetryTime   = anyFailed ? now : 0;
  }

void CancelPendingForLayer(string layerTag)
  {
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(!OrderSelect(ticket)) continue;
      if((int)OrderGetInteger(ORDER_MAGIC) != MagicNumber) continue;
      if(OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      if(StringFind(OrderGetString(ORDER_COMMENT), layerTag + "|") == 0)
         trade.OrderDelete(ticket);
     }
  }

//+------------------------------------------------------------------+
//| Filter Spread (ATR), Waktu, Sesi & Filling                       |
//+------------------------------------------------------------------+
bool IsSpreadHigh(double atrNow)
  {
   double point     = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double spreadVal = (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * point;
   if(atrNow <= 0.0 || point <= 0.0) return false;
   return (spreadVal > MaxSpreadATR * atrNow);
  }

bool IsDayAllowed()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   switch(dt.day_of_week)
     {
      case 0: return TradeSunday;
      case 1: return TradeMonday;
      case 2: return TradeTuesday;
      case 3: return TradeWednesday;
      case 4: return TradeThursday;
      case 5: return TradeFriday;
      case 6: return TradeSaturday;
      default: return false;
     }
  }

bool InHourRange(int h, int startH, int endH)
  {
   if(startH == endH) return true;
   if(startH < endH)  return (h >= startH && h < endH);
   return (h >= startH || h < endH);
  }

bool IsSessionAllowed()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   int  h       = dt.hour;
   bool allowed = false;
   if(EnableAsianSession  && InHourRange(h, AsianStartHour,  AsianEndHour))  allowed = true;
   if(EnableLondonSession && InHourRange(h, LondonStartHour, LondonEndHour)) allowed = true;
   if(EnableUSSession     && InHourRange(h, USStartHour,     USEndHour))     allowed = true;
   return allowed;
  }

bool IsPastWeekendCloseHour()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   return (dt.day_of_week == 5 && dt.hour >= WeekendCloseHour);
  }

void CheckWeekendClose()
  {
   if(!IsPastWeekendCloseHour()) return;
   CloseAllMyPositionsAndOrders();
  }

void SetAutoFillingType()
  {
   ENUM_SYMBOL_TRADE_EXECUTION execMode = (ENUM_SYMBOL_TRADE_EXECUTION)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_EXEMODE);
   uint filling = (uint)SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE);

   if(execMode == SYMBOL_TRADE_EXECUTION_EXCHANGE)
     {
      trade.SetTypeFilling(ORDER_FILLING_RETURN);
      return;
     }
   if((filling & SYMBOL_FILLING_FOK) != 0)      trade.SetTypeFilling(ORDER_FILLING_FOK);
   else if((filling & SYMBOL_FILLING_IOC) != 0) trade.SetTypeFilling(ORDER_FILLING_IOC);
   else                                         trade.SetTypeFilling(ORDER_FILLING_RETURN);
  }

//+------------------------------------------------------------------+
//| Custom Optimization Column: Win Rate (%)                         |
//+------------------------------------------------------------------+
double OnTester()
  {
   double trades = TesterStatistics(STAT_TRADES);
   if(trades <= 0.0) return 0.0;

   if(TesterMinTrades > 0 && trades < TesterMinTrades)
      return 0.0;

   if(TesterRequireProfit && TesterStatistics(STAT_PROFIT) <= 0.0)
      return 0.0;

   double winRate = (TesterStatistics(STAT_PROFIT_TRADES) / trades) * 100.0;
   return NormalizeDouble(winRate, 2);
  }
//+------------------------------------------------------------------+

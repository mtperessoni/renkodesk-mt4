//+------------------------------------------------------------------+
//|                                                       Market.mqh |
//| Reads one pair's inputs for the strength filter at a decision     |
//| time. Shared by the CurrencyScanner panel and the CurrencyStudy.  |
//+------------------------------------------------------------------+
#property strict
#include "Strength.mqh"

struct CsSettings
  {
   int               efficiencyBars; // H1 bars in the efficiency ratio
   int               atrFast;        // H1 bars in the recent ATR
   int               atrSlow;        // H1 bars in the long ATR
   int               adrDays;        // days in the average daily range
   double            brickFactor;    // suggested brick as a share of the 24-bar H1 ATR
  };

void CsDefaults(CsSettings &s,const double brickFactor)
  {
   s.efficiencyBars=12;
   s.atrFast=6;
   s.atrSlow=120;
   s.adrDays=20;
   s.brickFactor=brickFactor;
  }

// The `fast` H1 bars ending at shift h1 against the same clock hours on `days` earlier days.
// The study compares it with the panel's ratio; the panel keeps atrSlow (research/atr-by-hour-2026-12.md).
double CsSessionAtrRatio(const string sym,const int h1,const int fast,const int days)
  {
   // Twice the days plus ten covers weekends and holidays.
   int count=fast+(days*2+10)*24;
   datetime t[];
   double hi[],lo[],cl[];
   ArraySetAsSeries(t,true);
   ArraySetAsSeries(hi,true);
   ArraySetAsSeries(lo,true);
   ArraySetAsSeries(cl,true);
   int got=CopyTime(sym,PERIOD_H1,h1,count+1,t);
   if(got<fast+1 || CopyHigh(sym,PERIOD_H1,h1,got,hi)!=got || CopyLow(sym,PERIOD_H1,h1,got,lo)!=got ||
      CopyClose(sym,PERIOD_H1,h1,got,cl)!=got)
      return(EMPTY_VALUE);
   double tr[];
   ArrayResize(tr,got-1);
   for(int k=0; k<got-1; k++)
      tr[k]=MathMax(hi[k],cl[k+1])-MathMin(lo[k],cl[k+1]);
   return(CsSessionRatio(t,tr,got-1,fast,days));
  }

struct CsRead
  {
   double            price;    // price at the decision
   double            c5;       // close five days back
   double            dayOpen;  // today's open
   double            atrD1;    // 14-day ATR of the closed days
   double            atrH1;    // 14-bar H1 ATR, in pips
   double            atrLong;  // H1 ATR over atrSlow bars, in pips: the pair's normal hourly range
   double            pip;
  };

double CsPip(const string sym)
  {
   int digits=(int)MarketInfo(sym,MODE_DIGITS);
   double point=MarketInfo(sym,MODE_POINT);
   return((digits==3 || digits==5) ? point*10 : point);
  }

// `decision` is a whole hour: the last H1 bar used is the one that ended at it. Live, the price is
// the current bid and today's range includes the forming bar; otherwise both stop at the decision.
bool CsReadPair(const string sym,const datetime decision,const bool live,const CsSettings &s,CsPair &x,CsRead &r)
  {
   int h1=iBarShift(sym,PERIOD_H1,decision-3600,true);
   if(h1<0)
      return(false);
   // Live, today is the forming daily bar even in its first hour, when decision-1 is still yesterday.
   int d1=live ? 0 : iBarShift(sym,PERIOD_D1,decision-1,false);
   datetime dayStart=iTime(sym,PERIOD_D1,d1);
   if(d1<0 || dayStart<=0 || (!live && dayStart>decision-1) || iBars(sym,PERIOD_D1)<d1+s.adrDays+15)
      return(false);
   if(iBars(sym,PERIOD_H1)<h1+s.atrSlow+s.efficiencyBars+2)
      return(false);
   r.pip=CsPip(sym);
   r.price=live ? MarketInfo(sym,MODE_BID) : iClose(sym,PERIOD_H1,h1);
   r.c5=iClose(sym,PERIOD_D1,d1+5);
   r.dayOpen=iOpen(sym,PERIOD_D1,d1);
   r.atrD1=iATR(sym,PERIOD_D1,14,d1+1);
   r.atrH1=iATR(sym,PERIOD_H1,14,h1)/r.pip;
   if(r.atrD1<=0 || r.atrH1<=0 || r.price<=0)
      return(false);
   x.move5=(r.price-r.c5)/r.atrD1;
   x.moveToday=(r.price-r.dayOpen)/r.atrD1;

   double closes[];
   ArrayResize(closes,s.efficiencyBars+1);
   for(int k=0; k<=s.efficiencyBars; k++)
      closes[k]=iClose(sym,PERIOD_H1,h1+s.efficiencyBars-k);
   x.efficiency=CsEfficiency(closes,s.efficiencyBars,s.efficiencyBars);
   double slow=iATR(sym,PERIOD_H1,s.atrSlow,h1);
   r.atrLong=slow/r.pip;
   x.atrRatio=(slow>0) ? iATR(sym,PERIOD_H1,s.atrFast,h1)/slow : EMPTY_VALUE;

   double adr=0;
   for(int k=d1+1; k<=d1+s.adrDays; k++)
      adr+=iHigh(sym,PERIOD_D1,k)-iLow(sym,PERIOD_D1,k);
   adr/=s.adrDays;
   double hi=0,lo=0;
   if(live)
     {
      hi=iHigh(sym,PERIOD_D1,0);
      lo=iLow(sym,PERIOD_D1,0);
     }
   else
     {
      int first=iBarShift(sym,PERIOD_H1,dayStart,false);
      hi=r.dayOpen;
      lo=r.dayOpen;
      for(int k=first; k>=h1; k--)
         if(iTime(sym,PERIOD_H1,k)>=dayStart)
           {
            hi=MathMax(hi,iHigh(sym,PERIOD_H1,k));
            lo=MathMin(lo,iLow(sym,PERIOD_H1,k));
           }
     }
   x.adrUsed=(adr>0) ? (hi-lo)/adr : EMPTY_VALUE;
   x.brickPips=CsBrick(iATR(sym,PERIOD_H1,24,h1)/r.pip,s.brickFactor);
   return(true);
  }
//+------------------------------------------------------------------+

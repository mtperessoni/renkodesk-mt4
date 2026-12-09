//+------------------------------------------------------------------+
//|                                                    TrendDump.mq4 |
//| Writes the bars and the TrendMA, VwapVwma and TrendHisto values   |
//| (default inputs, except TrendMA's pullback arrows switched on) of |
//| every open chart that carries one of them, one CSV per chart,     |
//| for tools/trend-check.js.                                         |
//+------------------------------------------------------------------+
#property strict

#include <Trend/Common.mqh>

string Cell(const double v,const int digits) { return(v==EMPTY_VALUE ? "" : DoubleToString(v,digits)); }

bool Carries(const long id)
  {
   int windows=(int)ChartGetInteger(id,CHART_WINDOWS_TOTAL);
   for(int w=0; w<windows; w++)
      for(int i=ChartIndicatorsTotal(id,w)-1; i>=0; i--)
        {
         string name=ChartIndicatorName(id,w,i);
         if(StringFind(name,"TrendMA")==0 || StringFind(name,"VwapVwma")==0 || StringFind(name,"TrendHisto")==0)
            return(true);
        }
   return(false);
  }

// TrendHisto draws its histogram in one of four buffers.
double Hist(const string sym,const int period,const int s)
  {
   for(int b=0; b<4; b++)
     {
      double v=iCustom(sym,period,"TrendHisto",b,s);
      if(v!=EMPTY_VALUE)
         return(v);
     }
   return(EMPTY_VALUE);
  }

// A new bar that arrives during the dump shifts every later iCustom read by one bar, so each row
// checks its bar time and the whole file is redone when the history moved.
bool DumpOnce(const string sym,const int period)
  {
   int bars=iBars(sym,period);
   string name=StringFormat("Trend_%s_%d.csv",sym,period);
   int h=FileOpen(name,FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h<0)
     {
      PrintFormat("TrendDump: cannot write %s (error %d).",name,GetLastError());
      return(true);
     }
   MqlRates r[];
   ArraySetAsSeries(r,true);
   int got=CopyRates(sym,period,0,bars,r);
   int digits=(int)MarketInfo(sym,MODE_DIGITS);
   FileWriteString(h,"time,open,high,low,close,volume,point,"
                     "g3,g5,g8,g10,g12,g15,g30,g35,g40,g45,g50,g60,"
                     "border,ema200,ema100,vwap,ema21,ema14,vwma,buy,sell,"
                     "vv_vwap,vv_up,vv_dn,vv_vwma1,vv_vwma2,"
                     "hist,macro,hbuy,hsell\r\n");
   for(int s=got-1; s>=1; s--)
     {
      if(iTime(sym,period,s)!=r[s].time)
        {
         FileClose(h);
         return(false);
        }
      string line=StringFormat("%d,%s,%s,%s,%s,%I64d,%s",(long)r[s].time,
                               DoubleToString(r[s].open,digits),DoubleToString(r[s].high,digits),
                               DoubleToString(r[s].low,digits),DoubleToString(r[s].close,digits),
                               r[s].tick_volume,DoubleToString(MarketInfo(sym,MODE_POINT),digits+2));
      // ArrowMode is TrendMA's first input; the arrows are off by default, so switch them on to check them.
      for(int b=0; b<21; b++)
         line+=","+Cell(iCustom(sym,period,"TrendMA",ARROW_PULLBACK,b,s),10);
      for(int b=0; b<5; b++)
         line+=","+Cell(iCustom(sym,period,"VwapVwma",b,s),10);
      line+=","+Cell(Hist(sym,period,s),10);
      line+=","+Cell(iCustom(sym,period,"TrendHisto",4,s),10);
      line+=","+Cell(iCustom(sym,period,"TrendHisto",5,s),10);
      line+=","+Cell(iCustom(sym,period,"TrendHisto",6,s),10);
      FileWriteString(h,line+"\r\n");
     }
   FileClose(h);
   PrintFormat("TrendDump: %s, %d closed bars.",name,got-1);
   return(true);
  }

void Dump(const string sym,const int period)
  {
   for(int i=0; i<120 && iBars(sym,period)<=0; i++)
      Sleep(250);
   for(int attempt=0; attempt<5; attempt++)
      if(DumpOnce(sym,period))
         return;
   PrintFormat("TrendDump: %s %d kept changing, no file written.",sym,period);
  }

void OnStart()
  {
   // Started with the terminal, the script can run before the charts load their indicators.
   int found=0;
   for(int tries=0; tries<120 && found==0 && !IsStopped(); tries++)
     {
      for(long id=ChartFirst(); id>=0; id=ChartNext(id))
         if(Carries(id))
            found++;
      if(found==0)
         Sleep(250);
     }
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(Carries(id))
         Dump(ChartSymbol(id),ChartPeriod(id));
   if(found==0)
      Print("TrendDump: no chart carries TrendMA, VwapVwma or TrendHisto.");
   // run-portable.ps1 waits for this marker file.
   int done=FileOpen("TrendDump.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(done>=0)
     {
      FileWriteString(done,"END\r\n");
      FileClose(done);
     }
  }
//+------------------------------------------------------------------+

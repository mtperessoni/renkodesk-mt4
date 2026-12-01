//+------------------------------------------------------------------+
//|                                                   VolumeDump.mq4 |
//| Writes the bars and the VolumeFlow, VolumeZone and TickDelta      |
//| values (default inputs) of every open chart that carries one of   |
//| them, one CSV per chart, for tools/volume-check.js.               |
//+------------------------------------------------------------------+
#property strict

string Cell(const double v,const int digits) { return(v==EMPTY_VALUE ? "" : DoubleToString(v,digits)); }

bool Carries(const long id)
  {
   int windows=(int)ChartGetInteger(id,CHART_WINDOWS_TOTAL);
   for(int w=0; w<windows; w++)
      for(int i=ChartIndicatorsTotal(id,w)-1; i>=0; i--)
        {
         string name=ChartIndicatorName(id,w,i);
         if(StringFind(name,"VolumeFlow")==0 || StringFind(name,"VolumeZone")==0 || StringFind(name,"TickDelta")==0)
            return(true);
        }
   return(false);
  }

// TickDelta draws its per-bar value in one of four histogram buffers.
double Delta(const string sym,const int period,const int s)
  {
   for(int b=0; b<4; b++)
     {
      double v=iCustom(sym,period,"TickDelta",b,s);
      if(v!=EMPTY_VALUE)
         return(v);
     }
   return(EMPTY_VALUE);
  }

void Dump(const string sym,const int period)
  {
   for(int i=0; i<120 && iBars(sym,period)<=0; i++)
      Sleep(250);
   int bars=iBars(sym,period);
   string name=StringFormat("Volume_%s_%d.csv",sym,period);
   int h=FileOpen(name,FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h<0)
     {
      PrintFormat("VolumeDump: cannot write %s (error %d).",name,GetLastError());
      return;
     }
   MqlRates r[];
   ArraySetAsSeries(r,true);
   int got=CopyRates(sym,period,0,bars,r);
   int digits=(int)MarketInfo(sym,MODE_DIGITS);
   FileWriteString(h,"time,open,high,low,close,volume,realvol,flags,vfi,signal,histup,histdn,vzo,delta,cumdelta\r\n");
   for(int s=got-1; s>=1; s--)
     {
      FileWriteString(h,StringFormat("%d,%s,%s,%s,%s,%I64d,%I64d,%d,%s,%s,%s,%s,%s,%s,%s\r\n",
                                     (long)r[s].time,
                                     DoubleToString(r[s].open,digits),DoubleToString(r[s].high,digits),
                                     DoubleToString(r[s].low,digits),DoubleToString(r[s].close,digits),
                                     r[s].tick_volume,r[s].real_volume,r[s].spread,
                                     Cell(iCustom(sym,period,"VolumeFlow",0,s),10),Cell(iCustom(sym,period,"VolumeFlow",1,s),10),
                                     Cell(iCustom(sym,period,"VolumeFlow",2,s),10),Cell(iCustom(sym,period,"VolumeFlow",3,s),10),
                                     Cell(iCustom(sym,period,"VolumeZone",0,s),10),
                                     Cell(Delta(sym,period,s),10),Cell(iCustom(sym,period,"TickDelta",4,s),10)));
     }
   FileClose(h);
   PrintFormat("VolumeDump: %s, %d closed bars.",name,got-1);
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
      Print("VolumeDump: no chart carries VolumeFlow, VolumeZone or TickDelta.");
  }
//+------------------------------------------------------------------+

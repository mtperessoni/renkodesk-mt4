//+------------------------------------------------------------------+
//|                                               VolumeFlowDump.mq4 |
//| Writes the bars and the VolumeFlow values (default inputs) of     |
//| every open chart that carries VolumeFlow, one CSV per chart, for  |
//| tools/vfi-check.js.                                               |
//+------------------------------------------------------------------+
#property strict

string Cell(const double v,const int digits) { return(v==EMPTY_VALUE ? "" : DoubleToString(v,digits)); }

bool HasVolumeFlow(const long id)
  {
   int windows=(int)ChartGetInteger(id,CHART_WINDOWS_TOTAL);
   for(int w=0; w<windows; w++)
      for(int i=ChartIndicatorsTotal(id,w)-1; i>=0; i--)
         if(StringFind(ChartIndicatorName(id,w,i),"VolumeFlow")==0)
            return(true);
   return(false);
  }

void Dump(const string sym,const int period)
  {
   for(int i=0; i<120 && iBars(sym,period)<=0; i++)
      Sleep(250);
   int bars=iBars(sym,period);
   string name=StringFormat("VolumeFlow_%s_%d.csv",sym,period);
   int h=FileOpen(name,FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h<0)
     {
      PrintFormat("VolumeFlowDump: cannot write %s (error %d).",name,GetLastError());
      return;
     }
   int digits=(int)MarketInfo(sym,MODE_DIGITS);
   FileWriteString(h,"time,open,high,low,close,volume,vfi,signal,histup,histdn\r\n");
   for(int s=bars-1; s>=1; s--)
     {
      FileWriteString(h,StringFormat("%d,%s,%s,%s,%s,%d,%s,%s,%s,%s\r\n",
                                     (long)iTime(sym,period,s),
                                     DoubleToString(iOpen(sym,period,s),digits),DoubleToString(iHigh(sym,period,s),digits),
                                     DoubleToString(iLow(sym,period,s),digits),DoubleToString(iClose(sym,period,s),digits),
                                     iVolume(sym,period,s),
                                     Cell(iCustom(sym,period,"VolumeFlow",0,s),10),Cell(iCustom(sym,period,"VolumeFlow",1,s),10),
                                     Cell(iCustom(sym,period,"VolumeFlow",2,s),10),Cell(iCustom(sym,period,"VolumeFlow",3,s),10)));
     }
   FileClose(h);
   PrintFormat("VolumeFlowDump: %s, %d closed bars.",name,bars-1);
  }

void OnStart()
  {
   // Started with the terminal, the script can run before the charts load their indicators.
   int found=0;
   for(int tries=0; tries<120 && found==0 && !IsStopped(); tries++)
     {
      for(long id=ChartFirst(); id>=0; id=ChartNext(id))
         if(HasVolumeFlow(id))
            found++;
      if(found==0)
         Sleep(250);
     }
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(HasVolumeFlow(id))
         Dump(ChartSymbol(id),ChartPeriod(id));
   if(found==0)
      Print("VolumeFlowDump: no chart carries VolumeFlow.");
  }
//+------------------------------------------------------------------+

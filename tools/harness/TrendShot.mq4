//+------------------------------------------------------------------+
//|                                                    TrendShot.mq4 |
//| Harness script for the MRTrend profile. Removes VwapVwma and      |
//| TrendHisto from the renko chart so only TrendMA is left, then     |
//| saves two screenshots (wide and close). Writes                    |
//| MQL4\Files\TrendShot.txt. Copy it to MQL4\Scripts of the portable |
//| terminal; not deployed.                                           |
//+------------------------------------------------------------------+
#property strict

input int RenkoPeriod = 66;  // Offline period of the renko chart
input int WaitSeconds = 240; // Longest wait for the chart and its indicator

int g_out=-1;
void Line(const string s) { if(g_out>=0) { FileWriteString(g_out,s+"\r\n"); FileFlush(g_out); } }

long FindChart(const int period)
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartPeriod(id)==period)
         return(id);
   return(-1);
  }

bool HasTrendMA(const long id)
  {
   for(int i=ChartIndicatorsTotal(id,0)-1; i>=0; i--)
      if(ChartIndicatorName(id,0,i)=="TrendMA")
         return(true);
   return(false);
  }

void Shot(const long chart,const int scale,const string file)
  {
   ChartSetInteger(chart,CHART_BRING_TO_TOP,true);
   ChartSetInteger(chart,CHART_SCALE,scale);
   ChartNavigate(chart,CHART_END,0);
   ChartRedraw(chart);
   Sleep(3000);
   bool ok=ChartScreenShot(chart,file,1400,800,ALIGN_RIGHT);
   Line(StringFormat("screenshot %s: %s",file,ok ? "saved" : "failed, error "+IntegerToString(GetLastError())));
  }

void OnStart()
  {
   g_out=FileOpen("TrendShot.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   uint start=GetTickCount();
   long id=FindChart(RenkoPeriod);
   while(!IsStopped() && (id<0 || iBars(ChartSymbol(id),RenkoPeriod)<300 || !HasTrendMA(id)) && GetTickCount()-start<(uint)WaitSeconds*1000)
     {
      Sleep(1000);
      id=FindChart(RenkoPeriod);
     }
   if(id<0 || !HasTrendMA(id))
     {
      Line(StringFormat("M%d chart with TrendMA not found",RenkoPeriod));
      Line("END");
      FileClose(g_out);
      return;
     }
   Line(StringFormat("M%d: %d bricks",RenkoPeriod,iBars(ChartSymbol(id),RenkoPeriod)));
   ChartIndicatorDelete(id,0,"VwapVwma");
   for(int w=(int)ChartGetInteger(id,CHART_WINDOWS_TOTAL)-1; w>=1; w--)
      ChartIndicatorDelete(id,w,"TrendHisto");
   Sleep(3000);
   string labels="";
   for(int i=ObjectsTotal(id)-1; i>=0; i--)
     {
      string n=ObjectName(id,i);
      if(StringFind(n,"TrendMA_")==0)
         labels+=" | "+n+": "+ObjectGetString(id,n,OBJPROP_TEXT);
     }
   Line("labels"+labels);
   Shot(id,3,"trendma_wide.png");
   Shot(id,5,"trendma_close.png");
   Line("END");
   FileClose(g_out);
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                  ClassicShot.mq4 |
//| Harness script for the MRClassic profile, run twice around a     |
//| terminal restart. Phase 1 asks each builder to open its offline  |
//| chart, saves screenshots and closes the terminal so it saves the |
//| profile. Phase 2 logs and screenshots the charts after restart.  |
//| Writes MQL4\Files\ClassicShot<phase>.txt.                         |
//| Copy it to MQL4\Scripts of the portable terminal; not deployed.   |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

input int Phase         = 1;   // 1 before the restart, 2 after it
input int WaitSeconds   = 480; // Longest wait for each step
input int SettleSeconds = 20;  // Time the builders run before the charts are logged

int g_out=-1;
void Line(const string s) { if(g_out>=0) { FileWriteString(g_out,s+"\r\n"); FileFlush(g_out); } }

long FindChart(const string sym,const int period)
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartSymbol(id)==sym && ChartPeriod(id)==period)
         return(id);
   return(-1);
  }

// The M1 chart whose builder writes the given offline period.
long FindFeeder(const int period)
  {
   string name=StringFormat("MeanRenkoBuilder.M%d.",period);
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartPeriod(id)==PERIOD_M1 && ObjectsTotal(id)>0)
         for(int i=ObjectsTotal(id)-1; i>=0; i--)
            if(StringFind(ObjectName(id,i),name)==0)
               return(id);
   return(-1);
  }

long OpenOffline(const int period)
  {
   uint start=GetTickCount();
   long off=FindChart("EURUSD",period);
   while(!IsStopped() && off<0 && GetTickCount()-start<(uint)WaitSeconds*1000)
     {
      long feeder=FindFeeder(period);
      if(feeder>=0)
         EventChartCustom(feeder,7302,0,0,"");
      Sleep(2000);
      off=FindChart("EURUSD",period);
     }
   Line(off>=0 ? StringFormat("M%d open after %d s",period,(GetTickCount()-start)/1000) : StringFormat("M%d never opened",period));
   return(off);
  }

void Shot(const long chart,const string file)
  {
   ChartSetInteger(chart,CHART_BRING_TO_TOP,true);
   ChartSetInteger(chart,CHART_SCALE,3);
   ChartNavigate(chart,CHART_END,0);
   ChartRedraw(chart);
   Sleep(2000);
   bool ok=ChartScreenShot(chart,file,1400,700,ALIGN_RIGHT);
   Line(StringFormat("screenshot %s: %s",file,ok ? "saved" : "failed, error "+IntegerToString(GetLastError())));
  }

void Log(const int period)
  {
   int n=iBars("EURUSD",period);
   string s=StringFormat("M%d: %d bricks; last closed",period,n);
   for(int i=3; i>=1; i--)
      s+=StringFormat(" | %s O%.5f H%.5f L%.5f C%.5f",TimeToString(iTime("EURUSD",period,i),TIME_DATE|TIME_SECONDS),
                      iOpen("EURUSD",period,i),iHigh("EURUSD",period,i),iLow("EURUSD",period,i),iClose("EURUSD",period,i));
   Line(s);
  }

void OnStart()
  {
   g_out=FileOpen("ClassicShot"+IntegerToString(Phase)+".txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   long classic=OpenOffline(64);
   long mean=OpenOffline(63);
   Sleep(SettleSeconds*1000);
   if(classic>=0)
     {
      Log(64);
      Shot(classic,StringFormat("classic%d.png",Phase));
     }
   if(mean>=0)
     {
      Log(63);
      Shot(mean,StringFormat("mean%d.png",Phase));
     }
   Line("END");
   FileClose(g_out);
   Sleep(5000);
   // The terminal saves the profile only on a graceful close.
   if(Phase==1)
      TerminalClose(0);
  }
//+------------------------------------------------------------------+

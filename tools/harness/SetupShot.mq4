//+------------------------------------------------------------------+
//|                                                    SetupShot.mq4 |
//| Harness script for the README screenshots of the RenkoDesk setup. |
//| Opens EURUSD M15 charts with the setup templates (classic Renko   |
//| M63 and Mean Renko M64), asks each builder to open its offline    |
//| chart and applies RenkoDesk.tpl to it, opens EURUSD H1 with the   |
//| CurrencyScanner, and screenshots every chart. Expects             |
//| RenkoDesk.tpl, RenkoDesk-mean.tpl and RenkoDesk-scanner.tpl in    |
//| MQL4\Files, and a Default.tpl without the builder: two builders   |
//| of one symbol and period refuse to run. Writes SetupShot.txt.     |
//| Copy it to MQL4\Scripts of the portable terminal; not deployed.   |
//+------------------------------------------------------------------+
#property strict

input int WaitSeconds   = 480; // Longest wait for each step
input int SettleSeconds = 20;  // Time the charts run before the screenshots
input int ShotWidth     = 1400;
input int ShotHeight    = 800;

int g_out=-1;
void Line(const string s) { if(g_out>=0) { FileWriteString(g_out,s+"\r\n"); FileFlush(g_out); } }

long FindChart(const string sym,const int period)
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartSymbol(id)==sym && ChartPeriod(id)==period)
         return(id);
   return(-1);
  }

bool HasObjectPrefix(const long chart,const string prefix)
  {
   for(int i=ObjectsTotal(chart)-1; i>=0; i--)
      if(StringFind(ObjectName(chart,i),prefix)==0)
         return(true);
   return(false);
  }

bool HasIndicator(const long chart,const string name)
  {
   for(int w=0; w<(int)ChartGetInteger(chart,CHART_WINDOWS_TOTAL); w++)
      for(int i=ChartIndicatorsTotal(chart,w)-1; i>=0; i--)
         if(ChartIndicatorName(chart,w,i)==name)
            return(true);
   return(false);
  }

long OpenWithTemplate(const int period,const string tpl)
  {
   long id=ChartOpen("EURUSD",(ENUM_TIMEFRAMES)period);
   if(id<=0)
     {
      Line(StringFormat("cannot open EURUSD M%d, error %d",period,GetLastError()));
      return(-1);
     }
   bool ok=ChartApplyTemplate(id,"\\Files\\"+tpl);
   Line(StringFormat("EURUSD M%d opened, template %s: %s",period,tpl,ok ? "applied" : "failed, error "+IntegerToString(GetLastError())));
   return(id);
  }

// Sends the builder's open-chart event until its offline chart exists with enough bricks.
long OpenOffline(const long feeder,const int period)
  {
   uint start=GetTickCount();
   string prefix=StringFormat("MeanRenkoBuilder.M%d.",period);
   long off=-1;
   bool applied=false;
   while(!IsStopped() && GetTickCount()-start<(uint)WaitSeconds*1000)
     {
      off=FindChart("EURUSD",period);
      if(off>=0 && iBars("EURUSD",period)>=300 && HasIndicator(off,"TrendMA"))
         break;
      if(off>=0 && !applied)
        {
         // The setup template on the renko chart too: its builder copy removes itself there.
         applied=ChartApplyTemplate(off,"\\Files\\RenkoDesk.tpl");
         Line(StringFormat("M%d: RenkoDesk.tpl %s",period,applied ? "applied" : "failed, error "+IntegerToString(GetLastError())));
        }
      if(off<0 && HasObjectPrefix(feeder,prefix))
         EventChartCustom(feeder,7302,0,0,"");
      Sleep(2000);
     }
   Line(off>=0 ? StringFormat("M%d open after %d s, %d bricks, TrendMA %s",period,(GetTickCount()-start)/1000,
                              iBars("EURUSD",period),HasIndicator(off,"TrendMA") ? "on" : "missing")
               : StringFormat("M%d never opened",period));
   return(off);
  }

string ScannerState(const long chart)
  {
   return(ObjectFind(chart,"CurrencyScanner.state")>=0 ? ObjectGetString(chart,"CurrencyScanner.state",OBJPROP_TEXT) : "");
  }

void Shot(const long chart,const string file)
  {
   if(chart<0)
      return;
   ChartSetInteger(chart,CHART_BRING_TO_TOP,true);
   ChartNavigate(chart,CHART_END,0);
   ChartRedraw(chart);
   Sleep(3000);
   bool ok=ChartScreenShot(chart,file,ShotWidth,ShotHeight,ALIGN_RIGHT);
   Line(StringFormat("screenshot %s: %s",file,ok ? "saved" : "failed, error "+IntegerToString(GetLastError())));
  }

void OnStart()
  {
   g_out=FileOpen("SetupShot.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   long classicSrc=OpenWithTemplate(PERIOD_M15,"RenkoDesk.tpl");
   long meanSrc=OpenWithTemplate(PERIOD_M15,"RenkoDesk-mean.tpl");
   long scan=OpenWithTemplate(PERIOD_H1,"RenkoDesk-scanner.tpl");
   long classic=classicSrc>=0 ? OpenOffline(classicSrc,63) : -1;
   long mean=meanSrc>=0 ? OpenOffline(meanSrc,64) : -1;

   uint start=GetTickCount();
   while(!IsStopped() && scan>=0 && ScannerState(scan)!="ready" && GetTickCount()-start<(uint)WaitSeconds*1000)
      Sleep(2000);
   Line(StringFormat("scanner %s after %d s",scan>=0 ? ScannerState(scan) : "missing",(GetTickCount()-start)/1000));

   Sleep(SettleSeconds*1000);
   Shot(classic,"setup-renko.png");
   Shot(classicSrc,"setup-source.png");
   Shot(mean,"setup-mean-renko.png");
   Shot(scan,"setup-scanner.png");
   Line("END");
   FileClose(g_out);
  }
//+------------------------------------------------------------------+

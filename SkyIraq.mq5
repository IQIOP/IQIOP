//+------------------------------------------------------------------+
#property strict

input double Lot            = 0.02;
input double HedgeLot       = 0.01;
input double ProfitCloseUSD = 0.5;
input int    GridPoints     = 50;
input int    TrailPoints    = 30;
input int    MaxOrders      = 100000;
input int    Magic          = 777;

//+------------------------------------------------------------------+
int OnInit()
{
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
void OnTick()
{
   if(CountPositions()==0)
      StartHedge();

   AddGridOrders();
   TrailAll();
   CloseOnProfit();
}

//+------------------------------------------------------------------+
void StartHedge()
{
   OpenTrade(ORDER_TYPE_BUY,Lot);
   OpenTrade(ORDER_TYPE_SELL,HedgeLot);
}

//+------------------------------------------------------------------+
void AddGridOrders()
{
   if(CountPositions()>=MaxOrders)
      return;

   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);

   double lastBuy =LastPrice(POSITION_TYPE_BUY);
   double lastSell=LastPrice(POSITION_TYPE_SELL);

   if(lastBuy>0 && bid<=lastBuy-GridPoints*_Point)
      OpenTrade(ORDER_TYPE_BUY,Lot);

   if(lastSell>0 && bid>=lastSell+GridPoints*_Point)
      OpenTrade(ORDER_TYPE_SELL,HedgeLot);
}

//+------------------------------------------------------------------+
void TrailAll()
{
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);

   for(int i=0;i<PositionsTotal();i++)
   {
      ulong ticket=PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket))
         continue;
      if(PositionGetInteger(POSITION_MAGIC)!=Magic)
         continue;

      ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double sl=PositionGetDouble(POSITION_SL);

      if(type==POSITION_TYPE_BUY)
      {
         double newSL=bid-TrailPoints*_Point;
         if(sl==0 || newSL>sl)
            ModifySL(ticket,newSL);
      }
      else if(type==POSITION_TYPE_SELL)
      {
         double newSL=ask+TrailPoints*_Point;
         if(sl==0 || newSL<sl)
            ModifySL(ticket,newSL);
      }
   }
}

//+------------------------------------------------------------------+
void CloseOnProfit()
{
   if(TotalProfit()>=ProfitCloseUSD)
      CloseAll();
}

//+------------------------------------------------------------------+
double TotalProfit()
{
   double profit=0.0;

   for(int i=0;i<PositionsTotal();i++)
   {
      ulong ticket=PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket))
         continue;
      if(PositionGetInteger(POSITION_MAGIC)!=Magic)
         continue;

      profit+=PositionGetDouble(POSITION_PROFIT);
   }

   return(profit);
}

//+------------------------------------------------------------------+
double LastPrice(int type)
{
   double last=0.0;

   for(int i=0;i<PositionsTotal();i++)
   {
      ulong ticket=PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket))
         continue;
      if(PositionGetInteger(POSITION_MAGIC)!=Magic)
         continue;
      if(PositionGetInteger(POSITION_TYPE)!=type)
         continue;

      last=PositionGetDouble(POSITION_PRICE_OPEN);
   }

   return(last);
}

//+------------------------------------------------------------------+
void OpenTrade(ENUM_ORDER_TYPE type,double lot)
{
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);

   req.action   =TRADE_ACTION_DEAL;
   req.symbol   =_Symbol;
   req.volume   =lot;
   req.type     =type;
   req.magic    =Magic;
   req.deviation=30;
   req.price=(type==ORDER_TYPE_BUY)
             ? SymbolInfoDouble(_Symbol,SYMBOL_ASK)
             : SymbolInfoDouble(_Symbol,SYMBOL_BID);

   if(!OrderSend(req,res))
      Print("OrderSend failed: ",res.comment);
}

//+------------------------------------------------------------------+
void ModifySL(ulong ticket,double sl)
{
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);

   req.action  =TRADE_ACTION_SLTP;
   req.symbol  =_Symbol;
   req.position=ticket;
   req.sl      =sl;

   if(!OrderSend(req,res))
      Print("Modify SL failed: ",res.comment);
}

//+------------------------------------------------------------------+
void CloseAll()
{
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong ticket=PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket))
         continue;
      if(PositionGetInteger(POSITION_MAGIC)!=Magic)
         continue;

      ENUM_POSITION_TYPE type=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);

      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);

      req.action   =TRADE_ACTION_DEAL;
      req.position =ticket;
      req.symbol   =_Symbol;
      req.volume   =PositionGetDouble(POSITION_VOLUME);
      req.magic    =Magic;
      req.deviation=30;
      req.type =(type==POSITION_TYPE_BUY)?ORDER_TYPE_SELL:ORDER_TYPE_BUY;
      req.price=(type==POSITION_TYPE_BUY)
                ? SymbolInfoDouble(_Symbol,SYMBOL_BID)
                : SymbolInfoDouble(_Symbol,SYMBOL_ASK);

      if(!OrderSend(req,res))
         Print("Close failed: ",res.comment);
   }
}

//+------------------------------------------------------------------+
int CountPositions()
{
   int total=0;

   for(int i=0;i<PositionsTotal();i++)
   {
      ulong ticket=PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket))
         continue;
      if(PositionGetInteger(POSITION_MAGIC)!=Magic)
         continue;

      total++;
   }

   return(total);
}
//+------------------------------------------------------------------+

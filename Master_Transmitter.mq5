//+------------------------------------------------------------------+
//|                                         Master_Transmitter.mq5   |
//|                    Emisor Profesional + Botones Rápidos          |
//+------------------------------------------------------------------+
#property copyright "Experto Copy Trading"
#property version   "5.50"
#property strict

//--- PARÁMETROS CONFIGURABLES ---
input group "=== CONEXIÓN ==="
input string InpChannelName = "Canal_Principal"; // Nombre del canal

input group "=== PARÁMETROS DE EJECUCIÓN MAESTRA ==="
input double InpLote        = 0.01;  // Tamaño de Lote (Solo para la Maestra)
input double InpSLPips      = 50.0;  // Stop Loss (en pips)
input double InpTPPips      = 100.0; // Take Profit (en pips)
input int    InpMagic       = 7777;  // Magic Number Maestra

//--- VARIABLES GLOBALES ---
string FileName;

//+------------------------------------------------------------------+
//| Inicialización                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   FileName = InpChannelName + "_State.csv";
   EventSetMillisecondTimer(500); 
   
   // Creamos Botones en la pantalla de la Maestra
   CrearBoton("BtnBuyM", "🟢 COMPRAR (BUY)", 20, 20, 150, 40, clrDarkGreen);
   CrearBoton("BtnSellM", "🔴 VENDER (SELL)", 180, 20, 150, 40, clrDarkRed);
   
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   ObjectsDeleteAll(0, "BtnBuyM");
   ObjectsDeleteAll(0, "BtnSellM");
   Comment("");
}

//+------------------------------------------------------------------+
//| Radar Emisor (Escanea y envía cada 500ms)                        |
//+------------------------------------------------------------------+
void OnTimer()
{
   int totalPositions = PositionsTotal();
   int handle = FileOpen(FileName, FILE_WRITE|FILE_CSV|FILE_COMMON, ',');
   
   if(handle == INVALID_HANDLE) return;

   // Dejamos un espacio arriba para que no tape los botones
   string estado = "\n\n\n\n\n   📡 EMISOR MAESTRO ACTIVADO\n";
   estado += "   Canal: " + InpChannelName + " | Posiciones: " + IntegerToString(totalPositions) + "\n\n";

   for(int i = 0; i < totalPositions; i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;

      string symbol = PositionGetString(POSITION_SYMBOL);
      long   type   = PositionGetInteger(POSITION_TYPE); 
      double vol    = PositionGetDouble(POSITION_VOLUME);
      double sl     = PositionGetDouble(POSITION_SL);
      double tp     = PositionGetDouble(POSITION_TP);
      double openPx = PositionGetDouble(POSITION_PRICE_OPEN);

      FileWrite(handle, ticket, symbol, type, vol, openPx, sl, tp);
      estado += "   -> [" + symbol + "] " + (type==POSITION_TYPE_BUY ? "BUY" : "SELL") + " | SL: " + DoubleToString(sl, 5) + "\n";
   }

   FileClose(handle);
   Comment(estado);
}

//+------------------------------------------------------------------+
//| Detección de clics en los botones                                |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      if(sparam == "BtnBuyM") 
      {
         EjecutarOrdenMaestra(ORDER_TYPE_BUY);
         ObjectSetInteger(0, "BtnBuyM", OBJPROP_STATE, false); // Des-clicar el botón
      }
      if(sparam == "BtnSellM") 
      {
         EjecutarOrdenMaestra(ORDER_TYPE_SELL);
         ObjectSetInteger(0, "BtnSellM", OBJPROP_STATE, false); // Des-clicar el botón
      }
   }
}

//+------------------------------------------------------------------+
//| Función para abrir la orden con Stop Loss Automático             |
//+------------------------------------------------------------------+
void EjecutarOrdenMaestra(ENUM_ORDER_TYPE tipo)
{
   string sym = Symbol();
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   int digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double mult = (digits == 3 || digits == 5) ? 10.0 : 1.0; 

   double precio = (tipo == ORDER_TYPE_BUY) ? SymbolInfoDouble(sym, SYMBOL_ASK) : SymbolInfoDouble(sym, SYMBOL_BID);
   
   // Calculamos el Stop Loss y Take Profit matemáticamente
   double slDist = InpSLPips * point * mult;
   double tpDist = InpTPPips * point * mult;
   
   double sl = (tipo == ORDER_TYPE_BUY) ? precio - slDist : precio + slDist;
   double tp = (tipo == ORDER_TYPE_BUY) ? precio + tpDist : precio - tpDist;

   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   
   req.action       = TRADE_ACTION_DEAL;
   req.symbol       = sym;
   req.volume       = InpLote;
   req.type         = tipo;
   req.price        = precio;
   req.sl           = sl;
   req.tp           = tp;
   req.deviation    = 10;
   req.magic        = InpMagic;
   req.type_filling = ORDER_FILLING_IOC;

   if(!OrderSend(req, res)) 
      Print("❌ Error abriendo orden Maestra: ", res.retcode);
   else 
      Print("✅ Orden Maestra Abierta Exitosamente.");
}

//+------------------------------------------------------------------+
//| Función Auxiliar para dibujar los botones                        |
//+------------------------------------------------------------------+
void CrearBoton(string name, string text, int x, int y, int w, int h, color bg)
{
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 10);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
}
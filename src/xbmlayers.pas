unit XBMLayers;

{ Цветная композиция из монохромных XBM-масок.

  Каждый слой — обычное 1-битное изображение TXBMImage. Включённый пиксель
  слоя означает «здесь рисуется цвет слоя», выключенный — прозрачность.
  Слои выводятся снизу вверх, поэтому верхний слой перекрывает нижние.

  TXBMLayeredImage — модель (холст + слои + фон). Это не TComponent;
  для отображения используйте TXBMCompositeView (unit XBMLayersView). }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Math, Types, Graphics, LazMethodList, XBMImage;

const
  XBMLayersDefaultWidth = 16;
  XBMLayersDefaultHeight = 16;

type
  TXBMLayer = class;
  TXBMLayers = class;
  TXBMLayeredImage = class;

  { Слой: маска + цвет + видимость + смещение. }
  TXBMLayer = class(TCollectionItem)
  private
    FColor: TColor;
    FImage: TXBMImage;
    FName: string;
    FOffsetX: Integer;
    FOffsetY: Integer;
    FVisible: Boolean;
    function GetLayeredImage: TXBMLayeredImage;
    procedure ImageChanged(Sender: TObject);
    procedure SetColor(AValue: TColor);
    procedure SetName(const AValue: string);
    procedure SetOffsetX(AValue: Integer);
    procedure SetOffsetY(AValue: Integer);
    procedure SetVisible(AValue: Boolean);
  protected
    procedure DoChange; virtual;
    function GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;

    { Маска слоя; размер обычно совпадает с холстом. }
    property Image: TXBMImage read FImage;
    property LayeredImage: TXBMLayeredImage read GetLayeredImage;
  published
    property Name: string read FName write SetName;
    property Color: TColor read FColor write SetColor default clBlack;
    property Visible: Boolean read FVisible write SetVisible default True;
    property OffsetX: Integer read FOffsetX write SetOffsetX default 0;
    property OffsetY: Integer read FOffsetY write SetOffsetY default 0;
  end;

  { Коллекция слоёв. }
  TXBMLayers = class(TCollection)
  private
    FLayeredImage: TXBMLayeredImage;
    function GetItem(AIndex: Integer): TXBMLayer;
  protected
    procedure Notify(Item: TCollectionItem;
      Action: TCollectionNotification); override;
  public
    constructor Create(ALayeredImage: TXBMLayeredImage);
    property LayeredImage: TXBMLayeredImage read FLayeredImage;
    property Items[AIndex: Integer]: TXBMLayer read GetItem; default;
  end;

  { Холст с набором цветных слоёв. }
  TXBMLayeredImage = class(TPersistent)
  private
    FBackgroundColor: TColor;
    FChangeHandlers: TMethodList;
    FHeight: Integer;
    FLayers: TXBMLayers;
    FOnChange: TNotifyEvent;
    FUpdateCount: Integer;
    FWidth: Integer;
    procedure CollectionChanged(AItem: TCollectionItem;
      AAction: TCollectionNotification);
    procedure SetBackgroundColor(AValue: TColor);
    procedure SetHeight(AValue: Integer);
    procedure SetWidth(AValue: Integer);
  protected
    procedure Changed; virtual;
  public
    constructor Create(AWidth: Integer = XBMLayersDefaultWidth;
      AHeight: Integer = XBMLayersDefaultHeight); overload;
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;

    procedure BeginUpdate;
    procedure EndUpdate;

    function AddLayer(const AName: string = '';
      AColor: TColor = clBlack): TXBMLayer;
    procedure DeleteLayer(AIndex: Integer);
    procedure MoveLayer(AFrom, ATo: Integer);
    procedure ClearLayers;

    procedure SetSize(AWidth, AHeight: Integer;
      AResizeLayers: Boolean = True);

    procedure Render(ACanvas: TCanvas; AZoom: Integer = 1); overload;
    procedure Render(ACanvas: TCanvas; AZoom: Integer;
      const AOrigin: TPoint); overload;
    procedure RenderToBitmap(ABitmap: TBitmap; AZoom: Integer = 1;
      ADrawBackground: Boolean = True);
    function CompositeColorAt(X, Y: Integer): TColor;

    procedure AddChangeHandler(const AMethod: TNotifyEvent);
    procedure RemoveChangeHandler(const AMethod: TNotifyEvent);

    property Layers: TXBMLayers read FLayers;
  published
    property Width: Integer read FWidth write SetWidth
      default XBMLayersDefaultWidth;
    property Height: Integer read FHeight write SetHeight
      default XBMLayersDefaultHeight;
    property BackgroundColor: TColor read FBackgroundColor
      write SetBackgroundColor default clWhite;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

{ TXBMLayer }

constructor TXBMLayer.Create(ACollection: TCollection);
var
  Stack: TXBMLayeredImage;
begin
  inherited Create(ACollection);
  FImage := TXBMImage.Create(1, 1);
  FColor := clBlack;
  FVisible := True;
  FOffsetX := 0;
  FOffsetY := 0;

  { Коллекция уже знает о слое, но изображение создаётся только сейчас. }
  if Collection is TXBMLayers then
  begin
    Stack := TXBMLayers(Collection).LayeredImage;
    if Stack <> nil then
      FImage.SetSize(Stack.FWidth, Stack.FHeight);
  end;
  FImage.AddChangeHandler(@ImageChanged);
  DoChange;
end;

destructor TXBMLayer.Destroy;
begin
  FImage.RemoveChangeHandler(@ImageChanged);
  FImage.Free;
  inherited Destroy;
end;

function TXBMLayer.GetDisplayName: string;
begin
  if FName <> '' then
    Result := FName
  else
    Result := inherited GetDisplayName;
end;

function TXBMLayer.GetLayeredImage: TXBMLayeredImage;
begin
  if Collection is TXBMLayers then
    Result := TXBMLayers(Collection).LayeredImage
  else
    Result := nil;
end;

procedure TXBMLayer.ImageChanged(Sender: TObject);
begin
  DoChange;
end;

procedure TXBMLayer.DoChange;
var
  Stack: TXBMLayeredImage;
begin
  Stack := LayeredImage;
  if Stack <> nil then
    Stack.Changed;
end;

procedure TXBMLayer.SetColor(AValue: TColor);
begin
  if FColor = AValue then
    Exit;
  FColor := AValue;
  DoChange;
end;

procedure TXBMLayer.SetName(const AValue: string);
begin
  if FName = AValue then
    Exit;
  FName := AValue;
  DoChange;
end;

procedure TXBMLayer.SetOffsetX(AValue: Integer);
begin
  if FOffsetX = AValue then
    Exit;
  FOffsetX := AValue;
  DoChange;
end;

procedure TXBMLayer.SetOffsetY(AValue: Integer);
begin
  if FOffsetY = AValue then
    Exit;
  FOffsetY := AValue;
  DoChange;
end;

procedure TXBMLayer.SetVisible(AValue: Boolean);
begin
  if FVisible = AValue then
    Exit;
  FVisible := AValue;
  DoChange;
end;

{ TXBMLayers }

constructor TXBMLayers.Create(ALayeredImage: TXBMLayeredImage);
begin
  inherited Create(TXBMLayer);
  FLayeredImage := ALayeredImage;
end;

function TXBMLayers.GetItem(AIndex: Integer): TXBMLayer;
begin
  Result := TXBMLayer(inherited GetItem(AIndex));
end;

procedure TXBMLayers.Notify(Item: TCollectionItem;
  Action: TCollectionNotification);
begin
  inherited Notify(Item, Action);
  if FLayeredImage <> nil then
    FLayeredImage.CollectionChanged(Item, Action);
end;

{ TXBMLayeredImage }

constructor TXBMLayeredImage.Create(AWidth: Integer; AHeight: Integer);
begin
  inherited Create;
  FWidth := XBMLayersDefaultWidth;
  FHeight := XBMLayersDefaultHeight;
  FBackgroundColor := clWhite;
  FChangeHandlers := TMethodList.Create;
  FLayers := TXBMLayers.Create(Self);
  SetSize(AWidth, AHeight);
end;

destructor TXBMLayeredImage.Destroy;
begin
  FLayers.Free;
  FChangeHandlers.Free;
  inherited Destroy;
end;

procedure TXBMLayeredImage.Assign(Source: TPersistent);
var
  Src: TXBMLayeredImage;
  I: Integer;
  SrcLayer, DstLayer: TXBMLayer;
begin
  if Source = Self then
    Exit;
  if not (Source is TXBMLayeredImage) then
  begin
    inherited Assign(Source);
    Exit;
  end;

  Src := TXBMLayeredImage(Source);
  BeginUpdate;
  try
    FBackgroundColor := Src.FBackgroundColor;
    FWidth := Src.FWidth;
    FHeight := Src.FHeight;
    FLayers.Clear;
    for I := 0 to Src.FLayers.Count - 1 do
    begin
      SrcLayer := Src.FLayers[I];
      DstLayer := TXBMLayer(FLayers.Add);
      DstLayer.FName := SrcLayer.FName;
      DstLayer.FColor := SrcLayer.FColor;
      DstLayer.FVisible := SrcLayer.FVisible;
      DstLayer.FOffsetX := SrcLayer.FOffsetX;
      DstLayer.FOffsetY := SrcLayer.FOffsetY;
      DstLayer.FImage.Assign(SrcLayer.FImage);
    end;
  finally
    EndUpdate;
  end;
end;

procedure TXBMLayeredImage.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TXBMLayeredImage.EndUpdate;
begin
  if FUpdateCount > 0 then
    Dec(FUpdateCount);
  if FUpdateCount = 0 then
    Changed;
end;

procedure TXBMLayeredImage.Changed;
begin
  if FUpdateCount > 0 then
    Exit;
  if Assigned(FOnChange) then
    FOnChange(Self);
  if FChangeHandlers <> nil then
    FChangeHandlers.CallNotifyEvents(Self);
end;

procedure TXBMLayeredImage.AddChangeHandler(const AMethod: TNotifyEvent);
begin
  if FChangeHandlers = nil then
    FChangeHandlers := TMethodList.Create;
  FChangeHandlers.Add(TMethod(AMethod));
end;

procedure TXBMLayeredImage.RemoveChangeHandler(const AMethod: TNotifyEvent);
begin
  if FChangeHandlers <> nil then
    FChangeHandlers.Remove(TMethod(AMethod));
end;

procedure TXBMLayeredImage.CollectionChanged(AItem: TCollectionItem;
  AAction: TCollectionNotification);
begin
  { При добавлении слой ещё не досоздан: уведомление отправит его
    конструктор после создания FImage. }
  if AAction = cnAdded then
    Exit;
  Changed;
end;

procedure TXBMLayeredImage.SetWidth(AValue: Integer);
begin
  SetSize(AValue, FHeight);
end;

procedure TXBMLayeredImage.SetHeight(AValue: Integer);
begin
  SetSize(FWidth, AValue);
end;

procedure TXBMLayeredImage.SetBackgroundColor(AValue: TColor);
begin
  if FBackgroundColor = AValue then
    Exit;
  FBackgroundColor := AValue;
  Changed;
end;

procedure TXBMLayeredImage.SetSize(AWidth, AHeight: Integer;
  AResizeLayers: Boolean);
var
  I: Integer;
begin
  if AWidth < 1 then
    AWidth := 1;
  if AHeight < 1 then
    AHeight := 1;
  if (AWidth > XBMMaxDimension) or (AHeight > XBMMaxDimension) or
     (Int64(AWidth) * AHeight > XBMMaxPixelCount) then
    raise EXBMImageError.CreateFmt(
      'Слишком большой размер слоя: %d x %d', [AWidth, AHeight]);

  if (AWidth = FWidth) and (AHeight = FHeight) then
    Exit;

  BeginUpdate;
  try
    FWidth := AWidth;
    FHeight := AHeight;
    if AResizeLayers then
      for I := 0 to FLayers.Count - 1 do
        FLayers[I].FImage.SetSize(AWidth, AHeight);
  finally
    EndUpdate;
  end;
end;

function TXBMLayeredImage.AddLayer(const AName: string;
  AColor: TColor): TXBMLayer;
begin
  BeginUpdate;
  try
    Result := TXBMLayer(FLayers.Add);
    Result.FName := AName;
    Result.FColor := AColor;
  finally
    EndUpdate;
  end;
end;

procedure TXBMLayeredImage.DeleteLayer(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= FLayers.Count) then
    Exit;
  BeginUpdate;
  try
    FLayers.Delete(AIndex);
  finally
    EndUpdate;
  end;
end;

procedure TXBMLayeredImage.MoveLayer(AFrom, ATo: Integer);
begin
  if (AFrom < 0) or (AFrom >= FLayers.Count) then
    Exit;
  if ATo < 0 then
    ATo := 0;
  if ATo >= FLayers.Count then
    ATo := FLayers.Count - 1;
  if AFrom = ATo then
    Exit;

  BeginUpdate;
  try
    FLayers[AFrom].Index := ATo;
  finally
    EndUpdate;
  end;
end;

procedure TXBMLayeredImage.ClearLayers;
begin
  if FLayers.Count = 0 then
    Exit;
  BeginUpdate;
  try
    FLayers.Clear;
  finally
    EndUpdate;
  end;
end;

procedure TXBMLayeredImage.Render(ACanvas: TCanvas; AZoom: Integer);
begin
  Render(ACanvas, AZoom, Point(0, 0));
end;

procedure TXBMLayeredImage.Render(ACanvas: TCanvas; AZoom: Integer;
  const AOrigin: TPoint);
var
  I, Row, Col, RowStart, RowEnd, ColStart, ColEnd, RunStart, Z: Integer;
  Layer: TXBMLayer;
  Img: TXBMImage;
  R: TRect;
begin
  if ACanvas = nil then
    Exit;
  if AZoom < 1 then
    AZoom := 1;
  Z := AZoom;
  ACanvas.Brush.Style := bsSolid;

  for I := 0 to FLayers.Count - 1 do
  begin
    Layer := FLayers[I];
    if (not Layer.FVisible) or (Layer.FImage = nil) then
      Continue;
    Img := Layer.FImage;

    RowStart := Max(0, -Layer.FOffsetY);
    RowEnd := Min(Img.Height - 1, FHeight - 1 - Layer.FOffsetY);
    if RowStart > RowEnd then
      Continue;
    ColStart := Max(0, -Layer.FOffsetX);
    ColEnd := Min(Img.Width - 1, FWidth - 1 - Layer.FOffsetX);
    if ColStart > ColEnd then
      Continue;

    ACanvas.Brush.Color := Layer.FColor;
    for Row := RowStart to RowEnd do
    begin
      Col := ColStart;
      while Col <= ColEnd do
      begin
        if Img.GetBit(Col, Row) then
        begin
          RunStart := Col;
          while (Col <= ColEnd) and Img.GetBit(Col, Row) do
            Inc(Col);
          R.Left := AOrigin.X + (Layer.FOffsetX + RunStart) * Z;
          R.Right := AOrigin.X + (Layer.FOffsetX + Col) * Z;
          R.Top := AOrigin.Y + (Layer.FOffsetY + Row) * Z;
          R.Bottom := R.Top + Z;
          ACanvas.FillRect(R);
        end
        else
          Inc(Col);
      end;
    end;
  end;
end;

procedure TXBMLayeredImage.RenderToBitmap(ABitmap: TBitmap; AZoom: Integer;
  ADrawBackground: Boolean);
var
  Z: Integer;
begin
  if ABitmap = nil then
    Exit;
  Z := AZoom;
  if Z < 1 then
    Z := 1;

  ABitmap.SetSize(FWidth * Z, FHeight * Z);
  ABitmap.Canvas.Brush.Style := bsSolid;
  if ADrawBackground then
  begin
    ABitmap.Canvas.Brush.Color := FBackgroundColor;
    ABitmap.Canvas.FillRect(Types.Rect(0, 0, ABitmap.Width, ABitmap.Height));
  end;
  Render(ABitmap.Canvas, Z, Point(0, 0));
end;

function TXBMLayeredImage.CompositeColorAt(X, Y: Integer): TColor;
var
  I, LX, LY: Integer;
  Layer: TXBMLayer;
begin
  Result := FBackgroundColor;
  if (X < 0) or (X >= FWidth) or (Y < 0) or (Y >= FHeight) then
    Exit;

  for I := FLayers.Count - 1 downto 0 do
  begin
    Layer := FLayers[I];
    if not Layer.FVisible then
      Continue;
    LX := X - Layer.FOffsetX;
    LY := Y - Layer.FOffsetY;
    if Layer.FImage.IsValidPixel(LX, LY) and Layer.FImage.GetBit(LX, LY) then
      Exit(Layer.FColor);
  end;
end;

end.

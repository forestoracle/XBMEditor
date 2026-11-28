unit XBMPView;

{ TXBMPreview — панель предпросмотра XBM-изображения.

  По умолчанию изображение рисуется в масштабе 1:1 (одна ячейка = один
  пиксель экрана). Свойство Zoom позволяет увеличить предпросмотр.
  Компонент не владеет изображением: перед освобождением TXBMImage
  свойство Image нужно очистить (Image := nil). }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, XBMImage;

type
  TXBMPreview = class(TGraphicControl)
  private
    FBackgroundColor: TColor;
    FBorderColor: TColor;
    FForegroundColor: TColor;
    FImage: TXBMImage;
    FShowBorder: Boolean;
    FZoom: Integer;
    procedure ImageChanged(Sender: TObject);
    procedure SetBackgroundColor(AValue: TColor);
    procedure SetBorderColor(AValue: TColor);
    procedure SetForegroundColor(AValue: TColor);
    procedure SetImage(AValue: TXBMImage);
    procedure SetShowBorder(AValue: Boolean);
    procedure SetZoom(AValue: Integer);
  protected
    procedure DrawTo(ACanvas: TCanvas); virtual;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    { Изображение для предпросмотра (не освобождается компонентом). }
    property Image: TXBMImage read FImage write SetImage;
  published
    property Align;
    property Anchors;
    property BackgroundColor: TColor read FBackgroundColor
      write SetBackgroundColor default clWhite;
    property BorderColor: TColor read FBorderColor write SetBorderColor
      default clGray;
    property Color;
    property Constraints;
    property Enabled;
    property Font;
    property ForegroundColor: TColor read FForegroundColor
      write SetForegroundColor default clBlack;
    property ParentColor;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ShowBorder: Boolean read FShowBorder write SetShowBorder
      default True;
    property ShowHint;
    property Visible;
    property Zoom: Integer read FZoom write SetZoom default 1;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseMove;
    property OnMouseUp;
  end;

implementation

{ TXBMPreview }

constructor TXBMPreview.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBackgroundColor := clWhite;
  FForegroundColor := clBlack;
  FBorderColor := clGray;
  FShowBorder := True;
  FZoom := 1;
  ParentColor := True;
  Color := clBtnFace;
end;

destructor TXBMPreview.Destroy;
begin
  if FImage <> nil then
    FImage.RemoveChangeHandler(@ImageChanged);
  inherited Destroy;
end;

procedure TXBMPreview.ImageChanged(Sender: TObject);
begin
  Invalidate;
end;

procedure TXBMPreview.SetImage(AValue: TXBMImage);
begin
  if FImage = AValue then
    Exit;

  if FImage <> nil then
    FImage.RemoveChangeHandler(@ImageChanged);
  FImage := AValue;
  if FImage <> nil then
    FImage.AddChangeHandler(@ImageChanged);

  Invalidate;
end;

procedure TXBMPreview.SetBackgroundColor(AValue: TColor);
begin
  if FBackgroundColor = AValue then
    Exit;
  FBackgroundColor := AValue;
  Invalidate;
end;

procedure TXBMPreview.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then
    Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TXBMPreview.SetForegroundColor(AValue: TColor);
begin
  if FForegroundColor = AValue then
    Exit;
  FForegroundColor := AValue;
  Invalidate;
end;

procedure TXBMPreview.SetShowBorder(AValue: Boolean);
begin
  if FShowBorder = AValue then
    Exit;
  FShowBorder := AValue;
  Invalidate;
end;

procedure TXBMPreview.SetZoom(AValue: Integer);
begin
  if AValue < 1 then
    AValue := 1;
  if AValue > 32 then
    AValue := 32;
  if FZoom = AValue then
    Exit;
  FZoom := AValue;
  Invalidate;
end;

procedure TXBMPreview.Paint;
begin
  DrawTo(Canvas);
end;

procedure TXBMPreview.DrawTo(ACanvas: TCanvas);
var
  ImgW, ImgH, OffX, OffY, Row, Col, RunStart, Z: Integer;
  ImgRect, R: TRect;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := Color;
  ACanvas.FillRect(ClientRect);

  if FImage = nil then
    Exit;

  Z := FZoom;
  ImgW := FImage.Width * Z;
  ImgH := FImage.Height * Z;
  OffX := (ClientWidth - ImgW) div 2;
  OffY := (ClientHeight - ImgH) div 2;
  if OffX < 0 then
    OffX := 0;
  if OffY < 0 then
    OffY := 0;

  ImgRect := Rect(OffX, OffY, OffX + ImgW, OffY + ImgH);
  ACanvas.Brush.Color := FBackgroundColor;
  ACanvas.FillRect(ImgRect);

  ACanvas.Brush.Color := FForegroundColor;
  for Row := 0 to FImage.Height - 1 do
  begin
    Col := 0;
    while Col < FImage.Width do
    begin
      if FImage.GetBit(Col, Row) then
      begin
        RunStart := Col;
        while (Col < FImage.Width) and FImage.GetBit(Col, Row) do
          Inc(Col);
        R.Left := OffX + RunStart * Z;
        R.Right := OffX + Col * Z;
        R.Top := OffY + Row * Z;
        R.Bottom := R.Top + Z;
        ACanvas.FillRect(R);
      end
      else
        Inc(Col);
    end;
  end;

  if FShowBorder then
  begin
    ACanvas.Brush.Style := bsClear;
    ACanvas.Pen.Style := psSolid;
    ACanvas.Pen.Width := 1;
    ACanvas.Pen.Color := FBorderColor;
    { Рамка рисуется снаружи изображения, чтобы не закрывать крайние
      пиксели при масштабе 1:1. }
    Types.InflateRect(ImgRect, 1, 1);
    ACanvas.Rectangle(ImgRect);
  end;
end;

end.

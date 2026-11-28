unit XBMLayersView;

{ TXBMCompositeView — отображение цветной композиции слоёв XBM.

  Компонент не владеет моделью TXBMLayeredImage: перед освобождением модели
  очистите свойство LayeredImage (LayeredImage := nil). }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, XBMLayers;

type
  TXBMCompositeView = class(TGraphicControl)
  private
    FBorderColor: TColor;
    FCheckerboard: Boolean;
    FCheckerSize: Integer;
    FLayeredImage: TXBMLayeredImage;
    FShowBorder: Boolean;
    FZoom: Integer;
    procedure LayeredImageChanged(Sender: TObject);
    procedure SetBorderColor(AValue: TColor);
    procedure SetCheckerboard(AValue: Boolean);
    procedure SetCheckerSize(AValue: Integer);
    procedure SetLayeredImage(AValue: TXBMLayeredImage);
    procedure SetShowBorder(AValue: Boolean);
    procedure SetZoom(AValue: Integer);
  protected
    procedure DrawCheckerboard(ACanvas: TCanvas; const ARect: TRect);
    procedure DrawTo(ACanvas: TCanvas); virtual;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    { Прямоугольник холста в клиентских координатах. }
    function ImageRect: TRect;

    { Композиция для отображения (не освобождается компонентом). }
    property LayeredImage: TXBMLayeredImage read FLayeredImage
      write SetLayeredImage;
  published
    property Align;
    property Anchors;
    property BorderColor: TColor read FBorderColor write SetBorderColor
      default clGray;
    property Checkerboard: Boolean read FCheckerboard write SetCheckerboard
      default False;
    property CheckerSize: Integer read FCheckerSize write SetCheckerSize
      default 8;
    property Color;
    property Constraints;
    property Enabled;
    property Font;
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

{ TXBMCompositeView }

constructor TXBMCompositeView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBorderColor := clGray;
  FCheckerboard := False;
  FCheckerSize := 8;
  FShowBorder := True;
  FZoom := 1;
  ParentColor := True;
  Color := clBtnFace;
end;

destructor TXBMCompositeView.Destroy;
begin
  if FLayeredImage <> nil then
    FLayeredImage.RemoveChangeHandler(@LayeredImageChanged);
  inherited Destroy;
end;

procedure TXBMCompositeView.LayeredImageChanged(Sender: TObject);
begin
  Invalidate;
end;

procedure TXBMCompositeView.SetLayeredImage(AValue: TXBMLayeredImage);
begin
  if FLayeredImage = AValue then
    Exit;
  if FLayeredImage <> nil then
    FLayeredImage.RemoveChangeHandler(@LayeredImageChanged);
  FLayeredImage := AValue;
  if FLayeredImage <> nil then
    FLayeredImage.AddChangeHandler(@LayeredImageChanged);
  Invalidate;
end;

procedure TXBMCompositeView.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then
    Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TXBMCompositeView.SetCheckerboard(AValue: Boolean);
begin
  if FCheckerboard = AValue then
    Exit;
  FCheckerboard := AValue;
  Invalidate;
end;

procedure TXBMCompositeView.SetCheckerSize(AValue: Integer);
begin
  if AValue < 2 then
    AValue := 2;
  if AValue > 64 then
    AValue := 64;
  if FCheckerSize = AValue then
    Exit;
  FCheckerSize := AValue;
  Invalidate;
end;

procedure TXBMCompositeView.SetShowBorder(AValue: Boolean);
begin
  if FShowBorder = AValue then
    Exit;
  FShowBorder := AValue;
  Invalidate;
end;

procedure TXBMCompositeView.SetZoom(AValue: Integer);
begin
  if AValue < 1 then
    AValue := 1;
  if AValue > 64 then
    AValue := 64;
  if FZoom = AValue then
    Exit;
  FZoom := AValue;
  Invalidate;
end;

function TXBMCompositeView.ImageRect: TRect;
var
  W, H: Integer;
begin
  Result := Types.Rect(0, 0, 0, 0);
  if FLayeredImage = nil then
    Exit;

  W := FLayeredImage.Width * FZoom;
  H := FLayeredImage.Height * FZoom;
  Result.Left := (ClientWidth - W) div 2;
  Result.Top := (ClientHeight - H) div 2;
  if Result.Left < 0 then
    Result.Left := 0;
  if Result.Top < 0 then
    Result.Top := 0;
  Result.Right := Result.Left + W;
  Result.Bottom := Result.Top + H;
end;

procedure TXBMCompositeView.DrawCheckerboard(ACanvas: TCanvas;
  const ARect: TRect);
var
  X, Y, X2, Y2, Cell, RowIndex, ColIndex: Integer;
begin
  Cell := FCheckerSize;
  if Cell < 2 then
    Cell := 2;

  RowIndex := 0;
  Y := ARect.Top;
  while Y < ARect.Bottom do
  begin
    ColIndex := 0;
    X := ARect.Left;
    while X < ARect.Right do
    begin
      if Odd(RowIndex + ColIndex) then
        ACanvas.Brush.Color := clWhite
      else
        ACanvas.Brush.Color := clSilver;
      X2 := X + Cell;
      if X2 > ARect.Right then
        X2 := ARect.Right;
      Y2 := Y + Cell;
      if Y2 > ARect.Bottom then
        Y2 := ARect.Bottom;
      ACanvas.FillRect(Types.Rect(X, Y, X2, Y2));
      Inc(X, Cell);
      Inc(ColIndex);
    end;
    Inc(Y, Cell);
    Inc(RowIndex);
  end;
end;

procedure TXBMCompositeView.DrawTo(ACanvas: TCanvas);
var
  R: TRect;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := Color;
  ACanvas.FillRect(ClientRect);

  if FLayeredImage = nil then
    Exit;

  R := ImageRect;
  if FCheckerboard then
    DrawCheckerboard(ACanvas, R)
  else
  begin
    ACanvas.Brush.Color := FLayeredImage.BackgroundColor;
    ACanvas.FillRect(R);
  end;

  FLayeredImage.Render(ACanvas, FZoom, Point(R.Left, R.Top));

  if FShowBorder then
  begin
    ACanvas.Brush.Style := bsClear;
    ACanvas.Pen.Style := psSolid;
    ACanvas.Pen.Width := 1;
    ACanvas.Pen.Color := FBorderColor;
    Types.InflateRect(R, 1, 1);
    ACanvas.Rectangle(R);
  end;
end;

procedure TXBMCompositeView.Paint;
begin
  DrawTo(Canvas);
end;

end.

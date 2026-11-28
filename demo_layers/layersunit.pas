unit LayersUnit;

{ Демонстрация цветной композиции из монохромных XBM-слоёв. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, Spin,
  ComCtrls, ExtCtrls, ColorBox, XBMImage, XBMLayers, XBMLayersView;

type
  { TLayersForm }
  TLayersForm = class(TForm)
    btnDelete: TButton;
    btnDown: TButton;
    btnDuplicate: TButton;
    btnReset: TButton;
    btnUp: TButton;
    cbBackground: TColorBox;
    cbLayerColor: TColorBox;
    chkCheckerboard: TCheckBox;
    chkVisible: TCheckBox;
    edZoom: TSpinEdit;
    lblBackground: TLabel;
    lblColor: TLabel;
    lblHint: TLabel;
    lblLayers: TLabel;
    lblZoom: TLabel;
    lbLayers: TListBox;
    pnlLayers: TPanel;
    pnlTop: TPanel;
    StatusBar: TStatusBar;
    View: TXBMCompositeView;
    procedure btnDeleteClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure btnDuplicateClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure btnUpClick(Sender: TObject);
    procedure cbBackgroundChange(Sender: TObject);
    procedure cbLayerColorChange(Sender: TObject);
    procedure chkCheckerboardChange(Sender: TObject);
    procedure chkVisibleChange(Sender: TObject);
    procedure edZoomChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure lbLayersSelectionChange(Sender: TObject; User: Boolean);
  private
    FLayered: TXBMLayeredImage;
    FUpdating: Boolean;
    function ActiveIndex: Integer;
    function ActiveLayer: TXBMLayer;
    function ActiveLayerName: string;
    procedure BuildSample;
    procedure LayersChanged(Sender: TObject);
    procedure MoveActiveLayer(ADelta: Integer);
    procedure RefreshLayerList;
    procedure SyncControls;
    procedure UpdateButtons;
    procedure UpdateStatus;
  public
  end;

var
  LayersForm: TLayersForm;

implementation

{$R *.lfm}

const
  LayerPalette: array[0..7] of TColor = (
    clRed, clGreen, clBlue, clFuchsia, clAqua, clOlive, clPurple, clGray);

function NextPaletteColor(ASeed: Integer): TColor;
begin
  Result := LayerPalette[ASeed mod Length(LayerPalette)];
end;

procedure FillDisc(AImage: TXBMImage; ACX, ACY, ARadius: Integer);
var
  X, Y: Integer;
begin
  for Y := 0 to AImage.Height - 1 do
    for X := 0 to AImage.Width - 1 do
      if Sqr(X - ACX) + Sqr(Y - ACY) <= Sqr(ARadius) then
        AImage.SetPixel(X, Y, True);
end;

procedure FillMaskRect(AImage: TXBMImage; AX, AY, AW, AH: Integer);
var
  X, Y: Integer;
begin
  for Y := AY to AY + AH - 1 do
    for X := AX to AX + AW - 1 do
      if AImage.IsValidPixel(X, Y) then
        AImage.SetPixel(X, Y, True);
end;

procedure DrawSmile(AImage: TXBMImage; ACX, ACY, ARadius,
  AThickness: Integer);
var
  X, Y, YArc: Integer;
begin
  for X := ACX - ARadius to ACX + ARadius do
  begin
    YArc := ACY + Round(Sqrt(Sqr(ARadius) - Sqr(X - ACX)));
    for Y := YArc to YArc + AThickness - 1 do
      if AImage.IsValidPixel(X, Y) then
        AImage.SetPixel(X, Y, True);
  end;
end;

{ TLayersForm }

procedure TLayersForm.FormCreate(Sender: TObject);
begin
  FUpdating := True;
  try
    FLayered := TXBMLayeredImage.Create(32, 32);
    FLayered.BackgroundColor := clWhite;
    FLayered.AddChangeHandler(@LayersChanged);

    View.LayeredImage := FLayered;
    View.Zoom := 8;
    BuildSample;

    cbBackground.Selected := FLayered.BackgroundColor;
    edZoom.Value := View.Zoom;
    chkCheckerboard.Checked := View.Checkerboard;
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  if FLayered.Layers.Count > 0 then
    lbLayers.ItemIndex := FLayered.Layers.Count - 1;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.FormDestroy(Sender: TObject);
begin
  View.LayeredImage := nil;
  if FLayered <> nil then
  begin
    FLayered.RemoveChangeHandler(@LayersChanged);
    FLayered.Free;
    FLayered := nil;
  end;
end;

procedure TLayersForm.BuildSample;
var
  Layer: TXBMLayer;
  X, Y, D2: Integer;
begin
  FLayered.BeginUpdate;
  try
    FLayered.ClearLayers;
    FLayered.SetSize(32, 32);

    Layer := FLayered.AddLayer('Основа', clYellow);
    FillDisc(Layer.Image, 16, 16, 13);

    Layer := FLayered.AddLayer('Тень', clOlive);
    for Y := 0 to 31 do
      for X := 0 to 31 do
      begin
        D2 := Sqr(X - 16) + Sqr(Y - 16);
        if (D2 <= Sqr(13)) and (D2 >= Sqr(10)) and
           ((X >= 16) or (Y >= 17)) then
          Layer.Image.SetPixel(X, Y, True);
      end;

    Layer := FLayered.AddLayer('Румянец', clFuchsia);
    FillDisc(Layer.Image, 9, 20, 2);
    FillDisc(Layer.Image, 23, 20, 2);

    Layer := FLayered.AddLayer('Черты', clBlack);
    FillDisc(Layer.Image, 11, 13, 2);
    FillDisc(Layer.Image, 21, 13, 2);
    DrawSmile(Layer.Image, 16, 16, 8, 2);

    Layer := FLayered.AddLayer('Блики', clWhite);
    FillMaskRect(Layer.Image, 10, 12, 2, 2);
    FillMaskRect(Layer.Image, 20, 12, 2, 2);
    FillMaskRect(Layer.Image, 12, 8, 2, 2);
  finally
    FLayered.EndUpdate;
  end;
end;

function TLayersForm.ActiveIndex: Integer;
begin
  Result := lbLayers.ItemIndex;
  if (Result < 0) or (Result >= FLayered.Layers.Count) then
    Result := -1;
end;

function TLayersForm.ActiveLayer: TXBMLayer;
var
  Index: Integer;
begin
  Index := ActiveIndex;
  if Index < 0 then
    Result := nil
  else
    Result := FLayered.Layers[Index];
end;

function TLayersForm.ActiveLayerName: string;
var
  Layer: TXBMLayer;
begin
  Layer := ActiveLayer;
  if Layer = nil then
    Result := ''
  else if Layer.Name <> '' then
    Result := Layer.Name
  else
    Result := Layer.DisplayName;
end;

procedure TLayersForm.LayersChanged(Sender: TObject);
begin
  if FUpdating then
    Exit;
  RefreshLayerList;
end;

procedure TLayersForm.RefreshLayerList;
var
  I, Sel: Integer;
  Layer: TXBMLayer;
  ItemCaption: string;
begin
  Sel := lbLayers.ItemIndex;

  FUpdating := True;
  try
    lbLayers.Items.BeginUpdate;
    try
      lbLayers.Items.Clear;
      for I := 0 to FLayered.Layers.Count - 1 do
      begin
        Layer := FLayered.Layers[I];
        if Layer.Name <> '' then
          ItemCaption := Layer.Name
        else
          ItemCaption := Layer.DisplayName;
        ItemCaption := Format('%d. %s', [I + 1, ItemCaption]);
        if not Layer.Visible then
          ItemCaption := ItemCaption + '  [скрыт]';
        lbLayers.Items.Add(ItemCaption);
      end;
    finally
      lbLayers.Items.EndUpdate;
    end;

    if FLayered.Layers.Count = 0 then
      Sel := -1
    else
    begin
      if Sel < 0 then
        Sel := FLayered.Layers.Count - 1;
      if Sel >= FLayered.Layers.Count then
        Sel := FLayered.Layers.Count - 1;
    end;
    lbLayers.ItemIndex := Sel;
    SyncControls;
  finally
    FUpdating := False;
  end;

  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.SyncControls;
var
  Layer: TXBMLayer;
begin
  Layer := ActiveLayer;
  if Layer = nil then
  begin
    cbLayerColor.Enabled := False;
    chkVisible.Enabled := False;
    cbLayerColor.Selected := clBlack;
    chkVisible.Checked := False;
  end
  else
  begin
    cbLayerColor.Enabled := True;
    chkVisible.Enabled := True;
    cbLayerColor.Selected := Layer.Color;
    chkVisible.Checked := Layer.Visible;
  end;
end;

procedure TLayersForm.UpdateButtons;
var
  Index, Count: Integer;
begin
  Index := ActiveIndex;
  Count := FLayered.Layers.Count;
  btnDuplicate.Enabled := Index >= 0;
  btnDelete.Enabled := Index >= 0;
  btnUp.Enabled := (Index >= 0) and (Index < Count - 1);
  btnDown.Enabled := Index > 0;
end;

procedure TLayersForm.UpdateStatus;
var
  Layer: TXBMLayer;
  VisibilityText: string;
begin
  Layer := ActiveLayer;
  if Layer = nil then
    StatusBar.SimpleText := Format(
      'Слоёв: %d; холст: %d x %d. Слои рисуются снизу вверх.',
      [FLayered.Layers.Count, FLayered.Width, FLayered.Height])
  else
  begin
    if Layer.Visible then
      VisibilityText := 'виден'
    else
      VisibilityText := 'скрыт';
    StatusBar.SimpleText := Format(
      'Слоёв: %d; холст: %d x %d; активный слой: %s (%s). ' +
      'Верхний слой перекрывает нижние.',
      [FLayered.Layers.Count, FLayered.Width, FLayered.Height,
       ActiveLayerName, VisibilityText]);
  end;
end;

procedure TLayersForm.MoveActiveLayer(ADelta: Integer);
var
  Index, NewIndex: Integer;
begin
  Index := ActiveIndex;
  if Index < 0 then
    Exit;
  NewIndex := Index + ADelta;
  if (NewIndex < 0) or (NewIndex >= FLayered.Layers.Count) then
    Exit;

  FUpdating := True;
  try
    FLayered.MoveLayer(Index, NewIndex);
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  lbLayers.ItemIndex := NewIndex;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.btnDuplicateClick(Sender: TObject);
var
  Src, NewLayer: TXBMLayer;
  SrcName: string;
begin
  Src := ActiveLayer;
  if Src = nil then
    Exit;
  SrcName := ActiveLayerName;

  FUpdating := True;
  try
    FLayered.BeginUpdate;
    try
      NewLayer := FLayered.AddLayer('Копия: ' + SrcName,
        NextPaletteColor(FLayered.Layers.Count));
      NewLayer.Image.Assign(Src.Image);
      NewLayer.OffsetX := Src.OffsetX;
      NewLayer.OffsetY := Src.OffsetY;
      NewLayer.Visible := Src.Visible;
    finally
      FLayered.EndUpdate;
    end;
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  lbLayers.ItemIndex := FLayered.Layers.Count - 1;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.btnDeleteClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := ActiveIndex;
  if Index < 0 then
    Exit;

  FUpdating := True;
  try
    FLayered.DeleteLayer(Index);
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  if FLayered.Layers.Count > 0 then
  begin
    if Index >= FLayered.Layers.Count then
      Index := FLayered.Layers.Count - 1;
    lbLayers.ItemIndex := Index;
  end;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.btnUpClick(Sender: TObject);
begin
  MoveActiveLayer(1);
end;

procedure TLayersForm.btnDownClick(Sender: TObject);
begin
  MoveActiveLayer(-1);
end;

procedure TLayersForm.btnResetClick(Sender: TObject);
begin
  FUpdating := True;
  try
    BuildSample;
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  if FLayered.Layers.Count > 0 then
    lbLayers.ItemIndex := FLayered.Layers.Count - 1;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.cbLayerColorChange(Sender: TObject);
var
  Layer: TXBMLayer;
begin
  if FUpdating then
    Exit;
  Layer := ActiveLayer;
  if Layer = nil then
    Exit;
  FUpdating := True;
  try
    Layer.Color := cbLayerColor.Selected;
  finally
    FUpdating := False;
  end;
  UpdateStatus;
end;

procedure TLayersForm.cbBackgroundChange(Sender: TObject);
begin
  if FUpdating or (FLayered = nil) then
    Exit;
  FUpdating := True;
  try
    FLayered.BackgroundColor := cbBackground.Selected;
  finally
    FUpdating := False;
  end;
  UpdateStatus;
end;

procedure TLayersForm.chkVisibleChange(Sender: TObject);
var
  Layer: TXBMLayer;
begin
  if FUpdating then
    Exit;
  Layer := ActiveLayer;
  if Layer = nil then
    Exit;
  FUpdating := True;
  try
    Layer.Visible := chkVisible.Checked;
  finally
    FUpdating := False;
  end;
  RefreshLayerList;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TLayersForm.chkCheckerboardChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  View.Checkerboard := chkCheckerboard.Checked;
end;

procedure TLayersForm.edZoomChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  View.Zoom := edZoom.Value;
end;

procedure TLayersForm.lbLayersSelectionChange(Sender: TObject; User: Boolean);
begin
  if FUpdating then
    Exit;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

end.

unit EditorUnit;

{ Демонстрация слоистого редактора XBM:
  активная маска редактируется сеткой, справа — цветная композиция. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, Spin,
  ComCtrls, ExtCtrls, ColorBox, Types, LCLType, XBMImage, XBMLayers,
  XBMLayersView, XBMGrid;

type
  { TEditorForm }
  TEditorForm = class(TForm)
    btnClearLayer: TButton;
    btnDelete: TButton;
    btnDown: TButton;
    btnDuplicate: TButton;
    btnExportLayer: TButton;
    btnInvertLayer: TButton;
    btnOpenLayer: TButton;
    btnRedo: TButton;
    btnReset: TButton;
    btnSaveLayer: TButton;
    btnUndo: TButton;
    btnUp: TButton;
    cbLayerColor: TColorBox;
    chkCheckerboard: TCheckBox;
    chkVisible: TCheckBox;
    edCellSize: TSpinEdit;
    edPreviewZoom: TSpinEdit;
    ExportDialog: TSaveDialog;
    lblCellSize: TLabel;
    lblColor: TLabel;
    lblComposite: TLabel;
    lblCompositeSize: TLabel;
    lblLayers: TLabel;
    lblPreviewZoom: TLabel;
    lbLayers: TListBox;
    OpenDialog: TOpenDialog;
    PixelGrid: TXBMGrid;
    pnlLayers: TPanel;
    pnlPreview: TPanel;
    pnlTop: TPanel;
    SaveDialog: TSaveDialog;
    ScrollBox: TScrollBox;
    StatusBar: TStatusBar;
    View: TXBMCompositeView;
    procedure btnClearLayerClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure btnDuplicateClick(Sender: TObject);
    procedure btnExportLayerClick(Sender: TObject);
    procedure btnInvertLayerClick(Sender: TObject);
    procedure btnOpenLayerClick(Sender: TObject);
    procedure btnRedoClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure btnSaveLayerClick(Sender: TObject);
    procedure btnUndoClick(Sender: TObject);
    procedure btnUpClick(Sender: TObject);
    procedure cbLayerColorChange(Sender: TObject);
    procedure chkCheckerboardChange(Sender: TObject);
    procedure chkVisibleChange(Sender: TObject);
    procedure edCellSizeChange(Sender: TObject);
    procedure edPreviewZoomChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lbLayersDrawItem(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
    procedure lbLayersSelectionChange(Sender: TObject; User: Boolean);
    procedure PixelGridGridSizeChange(Sender: TObject);
    procedure PixelGridHistoryChange(Sender: TObject);
    procedure PixelGridMouseLeave(Sender: TObject);
    procedure PixelGridMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure PixelGridPixelChange(Sender: TObject; ACol, ARow: Integer;
      AValue: Boolean);
  private
    FGridBound: Boolean;
    FLayered: TXBMLayeredImage;
    FUpdating: Boolean;
    function ActiveIndex: Integer;
    function ActiveLayer: TXBMLayer;
    function ActiveLayerName: string;
    procedure BindActiveLayer;
    procedure BuildSample;
    procedure DetachGrid;
    procedure ExportComposite(const AFileName: string);
    function LayerCaption(ALayer: TXBMLayer; AIndex: Integer): string;
    procedure LoadLayerFile(const AFileName: string);
    procedure MoveActiveLayer(ADelta: Integer);
    procedure RefreshLayerList;
    procedure SaveLayerFile(const AFileName: string);
    procedure ShowCellStatus(ACol, ARow: Integer);
    procedure SyncControls;
    procedure UpdateButtons;
    procedure UpdateStatus;
  public
  end;

var
  EditorForm: TEditorForm;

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

{ TEditorForm }

procedure TEditorForm.FormCreate(Sender: TObject);
begin
  OpenDialog.Options := OpenDialog.Options + [ofFileMustExist];
  SaveDialog.Options := SaveDialog.Options + [ofOverwritePrompt];
  ExportDialog.Options := ExportDialog.Options + [ofOverwritePrompt];

  FUpdating := True;
  try
    FLayered := TXBMLayeredImage.Create(32, 32);
    FLayered.BackgroundColor := clWhite;
    BuildSample;

    View.LayeredImage := FLayered;
    View.Zoom := 8;

    edCellSize.Value := PixelGrid.CellSize;
    edPreviewZoom.Value := View.Zoom;
    chkCheckerboard.Checked := View.Checkerboard;
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  FUpdating := True;
  try
    if FLayered.Layers.Count > 0 then
      lbLayers.ItemIndex := FLayered.Layers.Count - 1;
    SyncControls;
  finally
    FUpdating := False;
  end;

  BindActiveLayer;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.FormDestroy(Sender: TObject);
begin
  DetachGrid;
  View.LayeredImage := nil;
  FLayered.Free;
  FLayered := nil;
end;

procedure TEditorForm.BuildSample;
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

function TEditorForm.ActiveIndex: Integer;
begin
  Result := lbLayers.ItemIndex;
  if (Result < 0) or (Result >= FLayered.Layers.Count) then
    Result := -1;
end;

function TEditorForm.ActiveLayer: TXBMLayer;
var
  Index: Integer;
begin
  Index := ActiveIndex;
  if Index < 0 then
    Result := nil
  else
    Result := FLayered.Layers[Index];
end;

function TEditorForm.ActiveLayerName: string;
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

function TEditorForm.LayerCaption(ALayer: TXBMLayer; AIndex: Integer): string;
begin
  if ALayer.Name <> '' then
    Result := ALayer.Name
  else
    Result := ALayer.DisplayName;
  Result := Format('%d. %s', [AIndex + 1, Result]);
  if not ALayer.Visible then
    Result := Result + '  [скрыт]';
end;

procedure TEditorForm.BindActiveLayer;
var
  Layer: TXBMLayer;
begin
  Layer := ActiveLayer;
  if Layer = nil then
    DetachGrid
  else
  begin
    if (not FGridBound) or (PixelGrid.Image <> Layer.Image) then
    begin
      PixelGrid.Image := Layer.Image;
      FGridBound := True;
    end;
  end;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.DetachGrid;
begin
  if FGridBound then
  begin
    PixelGrid.Image := nil;
    FGridBound := False;
  end;
end;

procedure TEditorForm.RefreshLayerList;
var
  I, Sel: Integer;
begin
  Sel := lbLayers.ItemIndex;

  FUpdating := True;
  try
    lbLayers.Items.BeginUpdate;
    try
      lbLayers.Items.Clear;
      for I := 0 to FLayered.Layers.Count - 1 do
        lbLayers.Items.Add(LayerCaption(FLayered.Layers[I], I));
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
  lbLayers.Invalidate;
end;

procedure TEditorForm.SyncControls;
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

procedure TEditorForm.UpdateButtons;
var
  Index, Count: Integer;
  HasLayer: Boolean;
begin
  Index := ActiveIndex;
  Count := FLayered.Layers.Count;
  HasLayer := Index >= 0;

  btnDuplicate.Enabled := HasLayer;
  btnDelete.Enabled := HasLayer;
  btnUp.Enabled := HasLayer and (Index < Count - 1);
  btnDown.Enabled := HasLayer and (Index > 0);
  btnClearLayer.Enabled := HasLayer;
  btnInvertLayer.Enabled := HasLayer;
  btnOpenLayer.Enabled := HasLayer;
  btnSaveLayer.Enabled := HasLayer;
  btnExportLayer.Enabled := Count > 0;
  btnUndo.Enabled := PixelGrid.CanUndo;
  btnRedo.Enabled := PixelGrid.CanRedo;
end;

procedure TEditorForm.MoveActiveLayer(ADelta: Integer);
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
  FUpdating := True;
  try
    lbLayers.ItemIndex := NewIndex;
    SyncControls;
  finally
    FUpdating := False;
  end;
  BindActiveLayer;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.btnDuplicateClick(Sender: TObject);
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
  FUpdating := True;
  try
    lbLayers.ItemIndex := FLayered.Layers.Count - 1;
    SyncControls;
  finally
    FUpdating := False;
  end;
  BindActiveLayer;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.btnDeleteClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := ActiveIndex;
  if Index < 0 then
    Exit;

  FUpdating := True;
  try
    DetachGrid;
    FLayered.DeleteLayer(Index);
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  FUpdating := True;
  try
    if FLayered.Layers.Count = 0 then
      lbLayers.ItemIndex := -1
    else
    begin
      if Index >= FLayered.Layers.Count then
        Index := FLayered.Layers.Count - 1;
      lbLayers.ItemIndex := Index;
    end;
    SyncControls;
  finally
    FUpdating := False;
  end;
  BindActiveLayer;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.btnUpClick(Sender: TObject);
begin
  MoveActiveLayer(1);
end;

procedure TEditorForm.btnDownClick(Sender: TObject);
begin
  MoveActiveLayer(-1);
end;

procedure TEditorForm.btnResetClick(Sender: TObject);
begin
  FUpdating := True;
  try
    DetachGrid;
    BuildSample;
  finally
    FUpdating := False;
  end;

  RefreshLayerList;
  FUpdating := True;
  try
    if FLayered.Layers.Count > 0 then
      lbLayers.ItemIndex := FLayered.Layers.Count - 1;
    SyncControls;
  finally
    FUpdating := False;
  end;
  BindActiveLayer;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.cbLayerColorChange(Sender: TObject);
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
  lbLayers.Invalidate;
  UpdateStatus;
end;

procedure TEditorForm.chkVisibleChange(Sender: TObject);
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
  lbLayers.Invalidate;
end;

procedure TEditorForm.lbLayersSelectionChange(Sender: TObject; User: Boolean);
begin
  if FUpdating then
    Exit;
  BindActiveLayer;
  SyncControls;
  UpdateButtons;
  UpdateStatus;
end;

procedure TEditorForm.PixelGridGridSizeChange(Sender: TObject);
begin
  UpdateStatus;
end;

procedure TEditorForm.PixelGridHistoryChange(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TEditorForm.PixelGridPixelChange(Sender: TObject; ACol,
  ARow: Integer; AValue: Boolean);
begin
  ShowCellStatus(ACol, ARow);
end;

procedure TEditorForm.PixelGridMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  Col, Row: Integer;
begin
  if PixelGrid.CellAt(X, Y, Col, Row) then
    ShowCellStatus(Col, Row)
  else
    UpdateStatus;
end;

procedure TEditorForm.PixelGridMouseLeave(Sender: TObject);
begin
  UpdateStatus;
end;

procedure TEditorForm.ShowCellStatus(ACol, ARow: Integer);
var
  StateText: string;
begin
  if PixelGrid.Pixels[ACol, ARow] then
    StateText := 'включён'
  else
    StateText := 'выключен';
  StatusBar.SimpleText := Format('Слой: %s — (%d, %d), пиксель %s.',
    [ActiveLayerName, ACol, ARow, StateText]);
end;

procedure TEditorForm.UpdateStatus;
var
  Layer: TXBMLayer;
begin
  lblCompositeSize.Caption := Format('%d x %d px',
    [FLayered.Width, FLayered.Height]);

  Layer := ActiveLayer;
  if Layer = nil then
  begin
    StatusBar.SimpleText := Format(
      'Слоёв: %d; холст: %d x %d; активного слоя нет.',
      [FLayered.Layers.Count, FLayered.Width, FLayered.Height]);
    Exit;
  end;

  StatusBar.SimpleText := Format(
    'Слой: %s; маска: %d x %d; холст: %d x %d. ' +
    'ЛКМ — включить, ПКМ — выключить, Space — переключить.',
    [ActiveLayerName, PixelGrid.Columns, PixelGrid.Rows,
     FLayered.Width, FLayered.Height]);
end;

procedure TEditorForm.btnUndoClick(Sender: TObject);
begin
  PixelGrid.Undo;
  UpdateButtons;
  StatusBar.SimpleText := 'Отменено последнее изменение активного слоя';
end;

procedure TEditorForm.btnRedoClick(Sender: TObject);
begin
  PixelGrid.Redo;
  UpdateButtons;
  StatusBar.SimpleText := 'Изменение активного слоя повторено';
end;

procedure TEditorForm.btnClearLayerClick(Sender: TObject);
begin
  if ActiveLayer = nil then
    Exit;
  PixelGrid.ClearPixels(False);
  UpdateButtons;
  StatusBar.SimpleText := 'Слой очищен';
end;

procedure TEditorForm.btnInvertLayerClick(Sender: TObject);
begin
  if ActiveLayer = nil then
    Exit;
  PixelGrid.Invert;
  UpdateButtons;
  StatusBar.SimpleText := 'Слой инвертирован';
end;

procedure TEditorForm.chkCheckerboardChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  View.Checkerboard := chkCheckerboard.Checked;
end;

procedure TEditorForm.edPreviewZoomChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  View.Zoom := edPreviewZoom.Value;
end;

procedure TEditorForm.edCellSizeChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  PixelGrid.CellSize := edCellSize.Value;
end;

procedure TEditorForm.btnOpenLayerClick(Sender: TObject);
begin
  if ActiveLayer = nil then
    Exit;
  if OpenDialog.Execute then
    LoadLayerFile(OpenDialog.FileName);
end;

procedure TEditorForm.btnSaveLayerClick(Sender: TObject);
begin
  if ActiveLayer = nil then
    Exit;
  SaveDialog.FileName := 'layer.xbm';
  if SaveDialog.Execute then
    try
      SaveLayerFile(SaveDialog.FileName);
    except
      on E: Exception do
        MessageDlg('Не удалось сохранить XBM-слой:' + LineEnding + E.Message,
          mtError, [mbOK], 0);
    end;
end;

procedure TEditorForm.btnExportLayerClick(Sender: TObject);
begin
  if FLayered.Layers.Count = 0 then
    Exit;
  ExportDialog.FileName := 'composite.png';
  if ExportDialog.Execute then
    try
      ExportComposite(ExportDialog.FileName);
      StatusBar.SimpleText := 'Композиция экспортирована: ' +
        ExtractFileName(ExportDialog.FileName);
    except
      on E: Exception do
        MessageDlg('Не удалось экспортировать композицию:' + LineEnding +
          E.Message, mtError, [mbOK], 0);
    end;
end;

procedure TEditorForm.LoadLayerFile(const AFileName: string);
var
  Temp: TXBMImage;
begin
  if ActiveLayer = nil then
    Exit;

  Temp := TXBMImage.Create(1, 1);
  try
    try
      Temp.LoadFromFile(AFileName);

      if (Temp.Width <> FLayered.Width) or (Temp.Height <> FLayered.Height) then
      begin
        if MessageDlg(Format(
          'Размер XBM %d x %d отличается от холста %d x %d.' + LineEnding +
          'Изменить холст и размеры всех слоёв?',
          [Temp.Width, Temp.Height, FLayered.Width, FLayered.Height]),
          mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
          Exit;
        FLayered.SetSize(Temp.Width, Temp.Height);
      end;

      PixelGrid.AssignImage(Temp);
    except
      on E: Exception do
      begin
        MessageDlg('Не удалось загрузить XBM-слой:' + LineEnding + E.Message,
          mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    Temp.Free;
  end;

  UpdateButtons;
  UpdateStatus;
  StatusBar.SimpleText := 'Загружен слой: ' + ExtractFileName(AFileName);
end;

procedure TEditorForm.SaveLayerFile(const AFileName: string);
begin
  if ActiveLayer = nil then
    Exit;
  if Trim(PixelGrid.Image.Name) = '' then
    PixelGrid.Image.Name := ChangeFileExt(ExtractFileName(AFileName), '');
  PixelGrid.SaveToFile(AFileName);
  StatusBar.SimpleText := 'Сохранён слой: ' + ExtractFileName(AFileName);
end;

procedure TEditorForm.ExportComposite(const AFileName: string);
var
  Bmp: TBitmap;
  Png: TPortableNetworkGraphic;
begin
  Bmp := TBitmap.Create;
  try
    FLayered.RenderToBitmap(Bmp, 1);
    if SameText(ExtractFileExt(AFileName), '.png') then
    begin
      Png := TPortableNetworkGraphic.Create;
      try
        Png.Assign(Bmp);
        Png.SaveToFile(AFileName);
      finally
        Png.Free;
      end;
    end
    else
      Bmp.SaveToFile(AFileName);
  finally
    Bmp.Free;
  end;
end;

procedure TEditorForm.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if not (ssCtrl in Shift) or (ssAlt in Shift) then
    Exit;

  case Key of
    Ord('Z'):
      begin
        if ssShift in Shift then
          PixelGrid.Redo
        else
          PixelGrid.Undo;
        UpdateButtons;
        Key := 0;
      end;
    Ord('Y'):
      begin
        PixelGrid.Redo;
        UpdateButtons;
        Key := 0;
      end;
    Ord('O'):
      begin
        btnOpenLayerClick(nil);
        Key := 0;
      end;
    Ord('S'):
      begin
        btnSaveLayerClick(nil);
        Key := 0;
      end;
    Ord('E'):
      begin
        btnExportLayerClick(nil);
        Key := 0;
      end;
    Ord('I'):
      begin
        btnInvertLayerClick(nil);
        Key := 0;
      end;
  end;
end;

procedure TEditorForm.lbLayersDrawItem(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
var
  Layer: TXBMLayer;
  R: TRect;
  TextColor, BackColor: TColor;
  TextY: Integer;
begin
  if (Index < 0) or (Index >= FLayered.Layers.Count) then
    Exit;

  Layer := FLayered.Layers[Index];
  with lbLayers.Canvas do
  begin
    if odSelected in State then
    begin
      BackColor := clHighlight;
      TextColor := clHighlightText;
    end
    else
    begin
      BackColor := lbLayers.Color;
      TextColor := lbLayers.Font.Color;
    end;

    Brush.Style := bsSolid;
    Brush.Color := BackColor;
    FillRect(ARect);

    R := Rect(ARect.Left + 4, ARect.Top + 5,
      ARect.Left + 18, ARect.Bottom - 5);
    Brush.Color := Layer.Color;
    FillRect(R);

    Brush.Style := bsClear;
    Pen.Style := psSolid;
    Pen.Width := 1;
    Pen.Color := clGray;
    Rectangle(R);

    Font.Assign(lbLayers.Font);
    Font.Color := TextColor;
    Brush.Style := bsClear;
    TextY := ARect.Top +
      (ARect.Bottom - ARect.Top - TextHeight('X')) div 2;
    TextOut(ARect.Left + 24, TextY, LayerCaption(Layer, Index));
  end;
end;

end.

unit XBMGrid;

{ TXBMGrid — визуальная сетка пикселей XBM-изображения.

  Каждая ячейка сетки соответствует одному пикселю. Управление мышью:
    * ЛКМ по ячейке переключает пиксель; перетаскивание ЛКМ закрашивает
      пиксели тем значением, которое получилось при нажатии;
    * ПКМ (и перетаскивание ПКМ) выключает пиксели — режим стирания.

  Количество столбцов и строк задаётся свойствами Columns и Rows.
  Свойство AutoSizeToGrid автоматически подгоняет размер контроля под
  размер сетки (удобно размещать TXBMGrid внутри TScrollBox). }

{$mode objfpc}{$H+}

interface

uses
  Types, Classes, SysUtils, Graphics, Controls, LCLIntf, LCLType, Forms, XBMImage;

type
  { Событие изменения одного пикселя. }
  TXBMPixelChangeEvent = procedure(Sender: TObject; ACol, ARow: Integer;
    AValue: Boolean) of object;

const
  XBMGridDefaultCellSize = 16;
  XBMGridMinCellSize = 1;
  XBMGridMaxCellSize = 128;

type
  TXBMGrid = class(TCustomControl)
  private
    FActiveCol: Integer;
    FActiveRow: Integer;
    FAutoSizeToGrid: Boolean;
    FBorderColor: TColor;
    FCellSize: Integer;
    FChangeFromGrid: Boolean;
    FGridColor: TColor;
    FHistoryLock: Integer;
    FImage: TXBMImage;
    FOwnsImage: Boolean;
    FLastColumns: Integer;
    FLastRows: Integer;
    FOnGridSizeChange: TNotifyEvent;
    FOnHistoryChange: TNotifyEvent;
    FOnPixelChange: TXBMPixelChangeEvent;
    FPainting: Boolean;
    FPaintValue: Boolean;
    FPixelColor: TColor;
    FRedoStack: TList;
    FShowGrid: Boolean;
    FStrokeSnapshotTaken: Boolean;
    FUndoLimit: Integer;
    FUndoStack: TList;
    procedure DoGridSizeChange;
    procedure DoHistoryChange;
    procedure EnsureCellVisible(ACol, ARow: Integer);
    procedure FreeHistoryList(AStack: TList);
    function GetColumns: Integer;
    function GetPixels(ACol, ARow: Integer): Boolean;
    function GetRows: Integer;
    procedure ImageChanged(Sender: TObject);
    procedure PushUndoSnapshot;
    procedure RestoreSnapshot(ASnapshot: TXBMImage);
    procedure SetAutoSizeToGrid(AValue: Boolean);
    procedure SetBorderColor(AValue: TColor);
    procedure SetCellSize(AValue: Integer);
    procedure SetColumns(AValue: Integer);
    procedure SetGridColor(AValue: TColor);
    procedure SetImage(AValue: TXBMImage);
    procedure SetPixels(ACol, ARow: Integer; AValue: Boolean);
    procedure SetPixelColor(AValue: TColor);
    procedure SetRows(AValue: Integer);
    procedure SetShowGrid(AValue: Boolean);
    procedure SetUndoLimit(AValue: Integer);
    procedure UpdateControlSize;
  protected
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    { Возвращает координаты ячейки под точкой (X, Y) клиентской области. }
    function CellAt(X, Y: Integer; out ACol, ARow: Integer): Boolean;

    { Прямоугольник ячейки в координатах клиентской области. }
    function CellRect(ACol, ARow: Integer): TRect;

    procedure ClearPixels(AValue: Boolean = False);
    procedure Invert;
    procedure InvalidateCell(ACol, ARow: Integer);

    { Одновременно задаёт количество столбцов и строк. }
    procedure SetGridSize(AColumns, ARows: Integer);

    { Перемещает курсор сетки (активную ячейку) с ограничением по границам. }
    procedure SetActiveCell(ACol, ARow: Integer);

    { Заменяет изображение целиком (используется при загрузке XBM). }
    procedure AssignImage(ASource: TXBMImage);
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);

    { Отмена и повтор изменений. }
    procedure Undo;
    procedure Redo;
    procedure ClearHistory;
    function CanUndo: Boolean;
    function CanRedo: Boolean;

    { Само изображение; изменение через него тоже перерисовывает сетку.
      Можно присвоить внешнее изображение (например, маску слоя) — сетка
      НЕ становится его владельцем, но подписывается на изменения.
      Присвоение nil создаёт новое внутреннее пустое изображение. }
    property Image: TXBMImage read FImage write SetImage;

    { Доступ к пикселю по координатам сетки (столбец, строка). }
    property Pixels[ACol, ARow: Integer]: Boolean read GetPixels write SetPixels;

    property ActiveCol: Integer read FActiveCol;
    property ActiveRow: Integer read FActiveRow;
  published
    property Align;
    property Anchors;
    property AutoSizeToGrid: Boolean read FAutoSizeToGrid
      write SetAutoSizeToGrid default True;
    property BorderColor: TColor read FBorderColor write SetBorderColor
      default clGray;
    property CellSize: Integer read FCellSize write SetCellSize
      default XBMGridDefaultCellSize;
    property Color;
    property Columns: Integer read GetColumns write SetColumns
      default XBMDefaultWidth;
    property Constraints;
    property Enabled;
    property Font;
    property GridColor: TColor read FGridColor write SetGridColor
      default clSilver;
    property ParentColor;
    property ParentFont;
    property ParentShowHint;
    property PixelColor: TColor read FPixelColor write SetPixelColor
      default clBlack;
    property PopupMenu;
    property Rows: Integer read GetRows write SetRows
      default XBMDefaultHeight;
    property ShowGrid: Boolean read FShowGrid write SetShowGrid default True;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property UndoLimit: Integer read FUndoLimit write SetUndoLimit default 50;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnEnter;
    property OnExit;
    property OnGridSizeChange: TNotifyEvent read FOnGridSizeChange
      write FOnGridSizeChange;
    property OnHistoryChange: TNotifyEvent read FOnHistoryChange
      write FOnHistoryChange;
    property OnKeyDown;
    property OnKeyPress;
    property OnKeyUp;
    property OnMouseDown;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnMouseMove;
    property OnMouseUp;
    property OnPixelChange: TXBMPixelChangeEvent read FOnPixelChange
      write FOnPixelChange;
    property OnResize;
  end;

implementation

{ TXBMGrid }

constructor TXBMGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FUndoStack := TList.Create;
  FRedoStack := TList.Create;
  FUndoLimit := 50;
  FActiveCol := 0;
  FActiveRow := 0;

  FImage := TXBMImage.Create(XBMDefaultWidth, XBMDefaultHeight);
  FOwnsImage := True;
  FImage.AddChangeHandler(@ImageChanged);
  FLastColumns := FImage.Width;
  FLastRows := FImage.Height;

  FCellSize := XBMGridDefaultCellSize;
  FShowGrid := True;
  FGridColor := clSilver;
  FBorderColor := clGray;
  FPixelColor := clBlack;
  FAutoSizeToGrid := True;

  ParentColor := False;
  Color := clWhite;
  Cursor := crCross;
  DoubleBuffered := True;
  TabStop := True;
  ControlStyle := ControlStyle + [csOpaque];

  UpdateControlSize;
end;

destructor TXBMGrid.Destroy;
begin
  if FImage <> nil then
  begin
    FImage.RemoveChangeHandler(@ImageChanged);
    if FOwnsImage then
      FImage.Free;
    FImage := nil;
  end;
  FreeHistoryList(FUndoStack);
  FUndoStack.Free;
  FreeHistoryList(FRedoStack);
  FRedoStack.Free;
  inherited Destroy;
end;

procedure TXBMGrid.ImageChanged(Sender: TObject);
var
  SizeChanged: Boolean;
begin
  SizeChanged := (FImage.Width <> FLastColumns) or
                 (FImage.Height <> FLastRows);
  if SizeChanged then
  begin
    FLastColumns := FImage.Width;
    FLastRows := FImage.Height;
    if FActiveCol >= FImage.Width then
      FActiveCol := FImage.Width - 1;
    if FActiveRow >= FImage.Height then
      FActiveRow := FImage.Height - 1;
    UpdateControlSize;
  end;

  if not FChangeFromGrid then
    Invalidate;

  if SizeChanged then
    DoGridSizeChange;
end;

procedure TXBMGrid.DoGridSizeChange;
begin
  if Assigned(FOnGridSizeChange) then
    FOnGridSizeChange(Self);
end;

function TXBMGrid.GetColumns: Integer;
begin
  Result := FImage.Width;
end;

function TXBMGrid.GetRows: Integer;
begin
  Result := FImage.Height;
end;

function TXBMGrid.GetPixels(ACol, ARow: Integer): Boolean;
begin
  if not FImage.IsValidPixel(ACol, ARow) then
    Exit(False);
  Result := FImage.GetPixel(ACol, ARow);
end;

procedure TXBMGrid.SetPixels(ACol, ARow: Integer; AValue: Boolean);
begin
  if not FImage.IsValidPixel(ACol, ARow) then
    Exit;
  if FImage.GetPixel(ACol, ARow) = AValue then
    Exit;

  if FPainting then
  begin
    { Одна запись истории на весь мазок мышью. }
    if not FStrokeSnapshotTaken then
    begin
      PushUndoSnapshot;
      FStrokeSnapshotTaken := True;
    end;
  end
  else
    PushUndoSnapshot;

  FChangeFromGrid := True;
  try
    FImage.SetPixel(ACol, ARow, AValue);
  finally
    FChangeFromGrid := False;
  end;

  InvalidateCell(ACol, ARow);

  if Assigned(FOnPixelChange) then
    FOnPixelChange(Self, ACol, ARow, AValue);
end;

procedure TXBMGrid.SetColumns(AValue: Integer);
begin
  SetGridSize(AValue, FImage.Height);
end;

procedure TXBMGrid.SetRows(AValue: Integer);
begin
  SetGridSize(FImage.Width, AValue);
end;

procedure TXBMGrid.SetGridSize(AColumns, ARows: Integer);
begin
  if AColumns < 1 then
    AColumns := 1;
  if ARows < 1 then
    ARows := 1;
  if (AColumns = FImage.Width) and (ARows = FImage.Height) then
    Exit;
  PushUndoSnapshot;
  FImage.SetSize(AColumns, ARows);
end;

procedure TXBMGrid.SetCellSize(AValue: Integer);
begin
  if AValue < XBMGridMinCellSize then
    AValue := XBMGridMinCellSize;
  if AValue > XBMGridMaxCellSize then
    AValue := XBMGridMaxCellSize;
  if FCellSize = AValue then
    Exit;
  FCellSize := AValue;
  UpdateControlSize;
  Invalidate;
end;

procedure TXBMGrid.SetShowGrid(AValue: Boolean);
begin
  if FShowGrid = AValue then
    Exit;
  FShowGrid := AValue;
  Invalidate;
end;

procedure TXBMGrid.SetGridColor(AValue: TColor);
begin
  if FGridColor = AValue then
    Exit;
  FGridColor := AValue;
  Invalidate;
end;

procedure TXBMGrid.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then
    Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TXBMGrid.SetPixelColor(AValue: TColor);
begin
  if FPixelColor = AValue then
    Exit;
  FPixelColor := AValue;
  Invalidate;
end;

procedure TXBMGrid.SetAutoSizeToGrid(AValue: Boolean);
begin
  if FAutoSizeToGrid = AValue then
    Exit;
  FAutoSizeToGrid := AValue;
  if FAutoSizeToGrid then
    UpdateControlSize;
end;

procedure TXBMGrid.UpdateControlSize;
var
  NewWidth, NewHeight: Integer;
begin
  if not FAutoSizeToGrid then
    Exit;
  NewWidth := FImage.Width * FCellSize + 1;
  NewHeight := FImage.Height * FCellSize + 1;
  if (Width = NewWidth) and (Height = NewHeight) then
    Exit;
  SetBounds(Left, Top, NewWidth, NewHeight);
end;

procedure TXBMGrid.ClearPixels(AValue: Boolean);
begin
  if AValue then
  begin
    if FImage.IsFull then
      Exit;
  end
  else if FImage.IsEmpty then
    Exit;

  PushUndoSnapshot;
  FImage.Clear(AValue);
end;

procedure TXBMGrid.Invert;
begin
  PushUndoSnapshot;
  FImage.Invert;
end;

function TXBMGrid.CellAt(X, Y: Integer; out ACol, ARow: Integer): Boolean;
begin
  ACol := X div FCellSize;
  ARow := Y div FCellSize;
  Result := (X >= 0) and (Y >= 0) and FImage.IsValidPixel(ACol, ARow);
end;

function TXBMGrid.CellRect(ACol, ARow: Integer): TRect;
begin
  Result.Left := ACol * FCellSize;
  Result.Top := ARow * FCellSize;
  Result.Right := Result.Left + FCellSize;
  Result.Bottom := Result.Top + FCellSize;
end;

procedure TXBMGrid.InvalidateCell(ACol, ARow: Integer);
var
  R: TRect;
begin
  if not HandleAllocated then
    Exit;
  R := CellRect(ACol, ARow);
  InvalidateRect(Handle, @R, False);
end;

procedure TXBMGrid.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  Col, Row: Integer;
  NewValue: Boolean;
begin
  inherited MouseDown(Button, Shift, X, Y);

  if not (Button in [mbLeft, mbRight]) then
    Exit;
  if not CellAt(X, Y, Col, Row) then
    Exit;
  if CanFocus then
    SetFocus;

  if Button = mbLeft then
    NewValue := not FImage.GetPixel(Col, Row)
  else
    NewValue := False;

  FPaintValue := NewValue;
  FPainting := True;
  FStrokeSnapshotTaken := False;
  MouseCapture := True;
  SetActiveCell(Col, Row);
  SetPixels(Col, Row, NewValue);
end;

procedure TXBMGrid.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Col, Row: Integer;
begin
  inherited MouseMove(Shift, X, Y);

  if not FPainting then
    Exit;
  if not (ssLeft in Shift) and not (ssRight in Shift) then
  begin
    FPainting := False;
    Exit;
  end;

  if CellAt(X, Y, Col, Row) then
    SetPixels(Col, Row, FPaintValue);
end;

procedure TXBMGrid.MouseUp(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  if Button in [mbLeft, mbRight] then
  begin
    FPainting := False;
    MouseCapture := False;
  end;
  inherited MouseUp(Button, Shift, X, Y);
end;

procedure TXBMGrid.Paint;
var
  Col, Row, RunStart, W, H, CellW, CellH, LinePos: Integer;
  R: TRect;
begin
  W := FImage.Width;
  H := FImage.Height;
  CellW := FCellSize;
  CellH := FCellSize;

  { Фон выключенных пикселей. }
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);

  { Включённые пиксели рисуются горизонтальными полосами — так меньше
    вызовов отрисовки, чем при закрашивании каждой ячейки отдельно. }
  Canvas.Brush.Color := FPixelColor;
  for Row := 0 to H - 1 do
  begin
    Col := 0;
    while Col < W do
    begin
      if FImage.GetBit(Col, Row) then
      begin
        RunStart := Col;
        while (Col < W) and FImage.GetBit(Col, Row) do
          Inc(Col);
        R.Left := RunStart * CellW;
        R.Right := Col * CellW;
        R.Top := Row * CellH;
        R.Bottom := R.Top + CellH;
        Canvas.FillRect(R);
      end
      else
        Inc(Col);
    end;
  end;

  { Линии сетки. }
  if FShowGrid then
  begin
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Width := 1;
    Canvas.Pen.Color := FGridColor;

    for Col := 0 to W do
    begin
      LinePos := Col * CellW;
      Canvas.Line(LinePos, 0, LinePos, H * CellH);
    end;

    for Row := 0 to H do
    begin
      LinePos := Row * CellH;
      Canvas.Line(0, LinePos, W * CellW, LinePos);
    end;
  end;

  { Внешняя рамка. }
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := FBorderColor;
  Canvas.Rectangle(0, 0, Width, Height);

  { Рамка активной ячейки — только когда сетка в фокусе. }
  if Focused and not (csDesigning in ComponentState) then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.DrawFocusRect(CellRect(FActiveCol, FActiveRow));
  end;
end;

procedure TXBMGrid.DoEnter;
begin
  inherited DoEnter;
  if not (csDesigning in ComponentState) then
    InvalidateCell(FActiveCol, FActiveRow);
end;

procedure TXBMGrid.DoExit;
begin
  inherited DoExit;
  if not (csDesigning in ComponentState) then
    InvalidateCell(FActiveCol, FActiveRow);
end;

procedure TXBMGrid.KeyDown(var Key: Word; Shift: TShiftState);
var
  NewCol, NewRow: Integer;
  Handled: Boolean;
begin
  inherited KeyDown(Key, Shift);
  if Key = 0 then
    Exit;

  Handled := True;
  NewCol := FActiveCol;
  NewRow := FActiveRow;
  case Key of
    VK_LEFT:
      if NewCol > 0 then
        Dec(NewCol);
    VK_RIGHT:
      if NewCol < FImage.Width - 1 then
        Inc(NewCol);
    VK_UP:
      if NewRow > 0 then
        Dec(NewRow);
    VK_DOWN:
      if NewRow < FImage.Height - 1 then
        Inc(NewRow);
    VK_HOME:
      NewCol := 0;
    VK_END:
      NewCol := FImage.Width - 1;
    VK_SPACE, VK_RETURN:
      SetPixels(FActiveCol, FActiveRow,
        not FImage.GetPixel(FActiveCol, FActiveRow));
  else
    Handled := False;
  end;

  if (NewCol <> FActiveCol) or (NewRow <> FActiveRow) then
    SetActiveCell(NewCol, NewRow);

  if Handled then
    Key := 0;
end;

procedure TXBMGrid.DoHistoryChange;
begin
  if Assigned(FOnHistoryChange) then
    FOnHistoryChange(Self);
end;

procedure TXBMGrid.FreeHistoryList(AStack: TList);
var
  I: Integer;
begin
  for I := 0 to AStack.Count - 1 do
    TXBMImage(AStack[I]).Free;
  AStack.Clear;
end;

procedure TXBMGrid.PushUndoSnapshot;
var
  Snapshot: TXBMImage;
begin
  if FHistoryLock > 0 then
    Exit;

  Snapshot := FImage.Clone;
  FUndoStack.Add(Snapshot);
  while FUndoStack.Count > FUndoLimit do
  begin
    TXBMImage(FUndoStack[0]).Free;
    FUndoStack.Delete(0);
  end;

  FreeHistoryList(FRedoStack);
  DoHistoryChange;
end;

procedure TXBMGrid.RestoreSnapshot(ASnapshot: TXBMImage);
begin
  Inc(FHistoryLock);
  try
    FImage.Assign(ASnapshot);
  finally
    Dec(FHistoryLock);
  end;
end;

procedure TXBMGrid.SetActiveCell(ACol, ARow: Integer);
var
  OldCol, OldRow: Integer;
begin
  if ACol < 0 then
    ACol := 0;
  if ARow < 0 then
    ARow := 0;
  if ACol >= FImage.Width then
    ACol := FImage.Width - 1;
  if ARow >= FImage.Height then
    ARow := FImage.Height - 1;
  if (ACol = FActiveCol) and (ARow = FActiveRow) then
    Exit;

  OldCol := FActiveCol;
  OldRow := FActiveRow;
  FActiveCol := ACol;
  FActiveRow := ARow;

  if Focused then
  begin
    InvalidateCell(OldCol, OldRow);
    InvalidateCell(FActiveCol, FActiveRow);
  end;
  EnsureCellVisible(ACol, ARow);
end;

procedure TXBMGrid.EnsureCellVisible(ACol, ARow: Integer);
var
  Scroller: TScrollingWinControl;
  R: TRect;
  P: TPoint;
begin
  if not (Parent is TScrollingWinControl) then
    Exit;

  Scroller := TScrollingWinControl(Parent);
  P := ClientToParent(Point(0, 0), Scroller);
  R := CellRect(ACol, ARow);
  Types.OffsetRect(R, P.X, P.Y);

  if Scroller.HorzScrollBar.IsScrollBarVisible then
  begin
    if R.Left < 0 then
      Scroller.HorzScrollBar.Position :=
        Scroller.HorzScrollBar.Position + R.Left
    else if R.Right > Scroller.ClientWidth then
      Scroller.HorzScrollBar.Position :=
        Scroller.HorzScrollBar.Position + (R.Right - Scroller.ClientWidth);
  end;

  if Scroller.VertScrollBar.IsScrollBarVisible then
  begin
    if R.Top < 0 then
      Scroller.VertScrollBar.Position :=
        Scroller.VertScrollBar.Position + R.Top
    else if R.Bottom > Scroller.ClientHeight then
      Scroller.VertScrollBar.Position :=
        Scroller.VertScrollBar.Position + (R.Bottom - Scroller.ClientHeight);
  end;
end;

procedure TXBMGrid.SetUndoLimit(AValue: Integer);
begin
  if AValue < 1 then
    AValue := 1;
  if AValue > 1000 then
    AValue := 1000;
  if FUndoLimit = AValue then
    Exit;

  FUndoLimit := AValue;
  while FUndoStack.Count > FUndoLimit do
  begin
    TXBMImage(FUndoStack[0]).Free;
    FUndoStack.Delete(0);
  end;
end;

function TXBMGrid.CanUndo: Boolean;
begin
  Result := FUndoStack.Count > 0;
end;

function TXBMGrid.CanRedo: Boolean;
begin
  Result := FRedoStack.Count > 0;
end;

procedure TXBMGrid.Undo;
var
  Snapshot: TXBMImage;
begin
  if FUndoStack.Count = 0 then
    Exit;

  Snapshot := TXBMImage(FUndoStack[FUndoStack.Count - 1]);
  FUndoStack.Delete(FUndoStack.Count - 1);
  FRedoStack.Add(FImage.Clone);
  try
    RestoreSnapshot(Snapshot);
  finally
    Snapshot.Free;
  end;
  DoHistoryChange;
end;

procedure TXBMGrid.Redo;
var
  Snapshot: TXBMImage;
begin
  if FRedoStack.Count = 0 then
    Exit;

  Snapshot := TXBMImage(FRedoStack[FRedoStack.Count - 1]);
  FRedoStack.Delete(FRedoStack.Count - 1);
  FUndoStack.Add(FImage.Clone);
  while FUndoStack.Count > FUndoLimit do
  begin
    TXBMImage(FUndoStack[0]).Free;
    FUndoStack.Delete(0);
  end;
  try
    RestoreSnapshot(Snapshot);
  finally
    Snapshot.Free;
  end;
  DoHistoryChange;
end;

procedure TXBMGrid.ClearHistory;
begin
  FreeHistoryList(FUndoStack);
  FreeHistoryList(FRedoStack);
  DoHistoryChange;
end;

procedure TXBMGrid.SetImage(AValue: TXBMImage);
var
  OldImage: TXBMImage;
  OldOwned: Boolean;
  NewWidth, NewHeight: Integer;
begin
  if AValue = FImage then
    Exit;

  OldImage := FImage;
  OldOwned := FOwnsImage;
  if OldImage <> nil then
    OldImage.RemoveChangeHandler(@ImageChanged);

  if AValue = nil then
  begin
    NewWidth := FLastColumns;
    if NewWidth < 1 then
      NewWidth := XBMDefaultWidth;
    NewHeight := FLastRows;
    if NewHeight < 1 then
      NewHeight := XBMDefaultHeight;
    FImage := TXBMImage.Create(NewWidth, NewHeight);
    FOwnsImage := True;
  end
  else
  begin
    FImage := AValue;
    FOwnsImage := False;
  end;

  if OldOwned and (OldImage <> nil) then
    OldImage.Free;

  FImage.AddChangeHandler(@ImageChanged);
  FLastColumns := FImage.Width;
  FLastRows := FImage.Height;
  if FActiveCol >= FImage.Width then
    FActiveCol := FImage.Width - 1;
  if FActiveRow >= FImage.Height then
    FActiveRow := FImage.Height - 1;
  FPainting := False;
  FStrokeSnapshotTaken := False;

  ClearHistory;
  UpdateControlSize;
  Invalidate;
  DoGridSizeChange;
end;

procedure TXBMGrid.AssignImage(ASource: TXBMImage);
begin
  if (ASource = nil) or (ASource = FImage) then
    Exit;
  PushUndoSnapshot;
  FImage.Assign(ASource);
end;

procedure TXBMGrid.LoadFromFile(const AFileName: string);
var
  NewImage: TXBMImage;
begin
  NewImage := TXBMImage.Create(1, 1);
  try
    NewImage.LoadFromFile(AFileName);
    AssignImage(NewImage);
  finally
    NewImage.Free;
  end;
end;

procedure TXBMGrid.SaveToFile(const AFileName: string);
begin
  FImage.SaveToFile(AFileName);
end;

end.

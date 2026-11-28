program xbmgrid_tests;

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, Graphics, Classes, SysUtils, Controls, LCLType,
  XBMGrid, XBMImage, XBMPView;

type
  TEventLogger = class
  public
    SizeEvents: Integer;
    PixelEvents: Integer;
    HistoryEvents: Integer;
    LastCol: Integer;
    LastRow: Integer;
    LastValue: Boolean;
    procedure GridSizeChanged(Sender: TObject);
    procedure PixelChanged(Sender: TObject; ACol, ARow: Integer;
      AValue: Boolean);
    procedure HistoryChanged(Sender: TObject);
  end;

  TTestGrid = class(TXBMGrid)
  public
    procedure ClickCell(ACol, ARow: Integer; AButton: TMouseButton);
    procedure DragFromTo(ACol1, ARow1, ACol2, ARow2: Integer);
    procedure RenderTo(ACanvas: TCanvas);
    procedure SendKey(AKey: Word; AShift: TShiftState = []);
  end;

  TTestPreview = class(TXBMPreview)
  public
    procedure RenderTo(ACanvas: TCanvas);
  end;

var
  Failures: Integer = 0;

procedure Check(ACond: Boolean; const AMsg: string);
begin
  if ACond then
    WriteLn('OK   ', AMsg)
  else
  begin
    WriteLn('FAIL ', AMsg);
    Inc(Failures);
  end;
  Flush(Output);
end;

{ TEventLogger }

procedure TEventLogger.GridSizeChanged(Sender: TObject);
begin
  Inc(SizeEvents);
end;

procedure TEventLogger.PixelChanged(Sender: TObject; ACol, ARow: Integer;
  AValue: Boolean);
begin
  Inc(PixelEvents);
  LastCol := ACol;
  LastRow := ARow;
  LastValue := AValue;
end;

procedure TEventLogger.HistoryChanged(Sender: TObject);
begin
  Inc(HistoryEvents);
end;

{ TTestGrid }

procedure TTestGrid.ClickCell(ACol, ARow: Integer; AButton: TMouseButton);
var
  X, Y: Integer;
begin
  X := ACol * CellSize + CellSize div 2;
  Y := ARow * CellSize + CellSize div 2;
  MouseDown(AButton, [], X, Y);
  MouseMove([], X, Y);
  MouseUp(AButton, [], X, Y);
end;

procedure TTestGrid.DragFromTo(ACol1, ARow1, ACol2, ARow2: Integer);
var
  X1, Y1, X2, Y2, I: Integer;
begin
  X1 := ACol1 * CellSize + CellSize div 2;
  Y1 := ARow1 * CellSize + CellSize div 2;
  X2 := ACol2 * CellSize + CellSize div 2;
  Y2 := ARow2 * CellSize + CellSize div 2;
  MouseDown(mbLeft, [], X1, Y1);
  if ACol2 > ACol1 then
    for I := ACol1 + 1 to ACol2 do
      MouseMove([ssLeft], I * CellSize + CellSize div 2, Y1)
  else
    for I := ACol1 - 1 downto ACol2 do
      MouseMove([ssLeft], I * CellSize + CellSize div 2, Y1);
  MouseUp(mbLeft, [], X2, Y2);
end;

procedure TTestGrid.RenderTo(ACanvas: TCanvas);
var
  OldCanvas: TCanvas;
begin
  OldCanvas := Canvas;
  Canvas := ACanvas;
  try
    Paint;
  finally
    Canvas := OldCanvas;
  end;
end;

procedure TTestGrid.SendKey(AKey: Word; AShift: TShiftState);
var
  K: Word;
begin
  K := AKey;
  KeyDown(K, AShift);
end;

{ TTestPreview }

procedure TTestPreview.RenderTo(ACanvas: TCanvas);
begin
  DrawTo(ACanvas);
end;

procedure TestImageBasics;
var
  Img: TXBMImage;
begin
  Img := TXBMImage.Create;
  try
    Check((Img.Width = 16) and (Img.Height = 16), 'image: default size');
    Check(Img.IsEmpty, 'image: new image empty');
    Check(not Img.IsFull, 'image: new image not full');
    Check(not Img.GetPixel(3, 4), 'image: pixel initially off');

    Img.SetPixel(3, 4, True);
    Check(Img.GetPixel(3, 4), 'image: set pixel');
    Check(not Img.IsEmpty, 'image: not empty');

    Img.SetSize(32, 8);
    Check((Img.Width = 32) and (Img.Height = 8), 'image: resize');
    Check(Img.GetPixel(3, 4), 'image: resize preserves pixels');

    Img.SetSize(2, 2);
    Check(not Img.IsValidPixel(3, 4), 'image: crop');

    Check(Img.TogglePixel(1, 1), 'image: toggle on');
    Check(not Img.TogglePixel(1, 1), 'image: toggle off');

    Img.Clear(True);
    Check(Img.IsFull, 'image: clear fill');
    Img.Invert;
    Check(Img.IsEmpty, 'image: invert to empty');
  finally
    Img.Free;
  end;
end;

procedure TestXBM;
var
  Img, Img2: TXBMImage;
  Sample, Text, FileName: string;
  Col, Row: Integer;
  Same: Boolean;
begin
  Sample :=
    '/* Small test */' + LineEnding +
    '#define test_width 10' + LineEnding +
    '#define test_height 3' + LineEnding +
    '// line comment' + LineEnding +
    'static unsigned char test_bits[] = {' + LineEnding +
    '  0x01, 0x02, 0x00, 0xff, 0x00, 0x80 };' + LineEnding;

  Img := TXBMImage.Create(1, 1);
  try
    Img.LoadFromXBM(Sample);
    Check((Img.Width = 10) and (Img.Height = 3), 'xbm: dimensions');
    Check(Img.Name = 'test', 'xbm: name');
    Check(Img.Comment = 'Small test', 'xbm: comment');
    Check(Img.Pixels[0, 0], 'xbm: first pixel');
    Check(Img.Pixels[9, 0] and not Img.Pixels[8, 0],
      'xbm: second byte first bit');
    Check(Img.Pixels[8, 1] and Img.Pixels[9, 1], 'xbm: row 2 bits');
    Check(not (Img.Pixels[1, 0] or Img.Pixels[0, 1] or Img.Pixels[9, 2]),
      'xbm: zero bits');

    Text := Img.ToXBM;
    Check(Pos('#define test_width 10', Text) > 0, 'xbm: export width');
    Check(Pos('static unsigned char test_bits[] = {', Text) > 0,
      'xbm: export array');

    Img2 := TXBMImage.Create(1, 1);
    try
      Img2.LoadFromXBM(Text);
      Same := (Img2.Width = Img.Width) and (Img2.Height = Img.Height) and
        (Img2.Name = Img.Name) and (Img2.Comment = Img.Comment);
      for Row := 0 to Img.Height - 1 do
        for Col := 0 to Img.Width - 1 do
          if Img2.Pixels[Col, Row] <> Img.Pixels[Col, Row] then
            Same := False;
      Check(Same, 'xbm: round-trip');
    finally
      Img2.Free;
    end;

    try
      Img.LoadFromXBM('#define bad_width 8' + LineEnding +
        '#define bad_height 2' + LineEnding +
        'static unsigned char bad_bits[] = { 0x01 };');
      Check(False, 'xbm: short data raises');
    except
      on E: EXBMImageError do
        Check(True, 'xbm: short data raises');
    end;

    try
      Img.LoadFromXBM('int x = 1;');
      Check(False, 'xbm: missing array raises');
    except
      on E: EXBMImageError do
        Check(True, 'xbm: missing array raises');
    end;

    FileName := IncludeTrailingPathDelimiter(GetTempDir) + 'xbm_editor_test.xbm';
    try
      Img.LoadFromXBM(Sample);
      Img.SaveToFile(FileName);
      Img2 := TXBMImage.Create(1, 1);
      try
        Img2.LoadFromFile(FileName);
        Check((Img2.Width = 10) and Img2.Pixels[8, 1],
          'xbm: file round-trip');
      finally
        Img2.Free;
      end;
    finally
      DeleteFile(FileName);
    end;
  finally
    Img.Free;
  end;
end;

var
  Form: TForm;
  Grid: TTestGrid;
  PreviewControl: TTestPreview;
  Bmp: TBitmap;
  Logger: TEventLogger;
  Img, ExtImage: TXBMImage;
  FileName: string;
  Col, Row: Integer;

begin
  Application.Initialize;

  try
    TestImageBasics;
    TestXBM;
  except
    on E: Exception do
    begin
      WriteLn('EXCEPTION ', E.ClassName, ': ', E.Message);
      Flush(Output);
      Halt(2);
    end;
  end;

  Form := TForm.CreateNew(nil);
  try
    Form.SetBounds(100, 100, 700, 600);
    Grid := TTestGrid.Create(Form);
    Grid.Parent := Form;
    Grid.HandleNeeded;

    Check(Grid.Columns = 16, 'grid: default columns');
    Check(Grid.Rows = 16, 'grid: default rows');
    Check(Grid.CellSize = 16, 'grid: default cell size');
    Check((Grid.Width = 257) and (Grid.Height = 257), 'grid: autosize 16x16');

    Grid.SetGridSize(32, 24);
    Check((Grid.Columns = 32) and (Grid.Rows = 24), 'grid: set size');
    Check((Grid.Width = 32 * 16 + 1) and (Grid.Height = 24 * 16 + 1),
      'grid: autosize after resize');

    Grid.Pixels[1, 2] := True;
    Check(Grid.Pixels[1, 2], 'grid: pixels write/read');
    Grid.Invert;
    Check(not Grid.Pixels[1, 2] and Grid.Pixels[0, 0], 'grid: invert');
    Grid.ClearPixels(False);
    Grid.ClearHistory;

    Form.Show;
    Application.ProcessMessages;

    Grid.ClickCell(5, 5, mbLeft);
    Check(Grid.Pixels[5, 5], 'grid: LMB toggles on');
    Grid.ClickCell(5, 5, mbLeft);
    Check(not Grid.Pixels[5, 5], 'grid: LMB toggles off');
    Grid.ClickCell(5, 5, mbLeft);
    Grid.ClickCell(5, 5, mbRight);
    Check(not Grid.Pixels[5, 5], 'grid: RMB erases');

    Grid.ClearPixels(False);
    Grid.ClearHistory;
    Grid.DragFromTo(2, 2, 4, 2);
    Check(Grid.Pixels[2, 2] and Grid.Pixels[3, 2] and Grid.Pixels[4, 2],
      'grid: LMB drag paints');

    Check(Grid.CellAt(3 * 16 + 5, 4 * 16 + 7, Col, Row), 'grid: CellAt hit');
    Check((Col = 3) and (Row = 4), 'grid: CellAt coordinates');
    Check(not Grid.CellAt(32 * 16 + 5, 0, Col, Row),
      'grid: CellAt right border');
    Check(not Grid.CellAt(-1, 0, Col, Row), 'grid: CellAt negative');

    Form.ActiveControl := nil;
    Grid.ClearPixels(False);
    Grid.SetGridSize(4, 3);
    Grid.ClearPixels(False);
    Grid.Pixels[1, 1] := True;
    Bmp := TBitmap.Create;
    try
      Bmp.SetSize(Grid.Width, Grid.Height);
      Grid.RenderTo(Bmp.Canvas);
      Check(Bmp.Canvas.Pixels[1 * 16 + 8, 1 * 16 + 8] = clBlack,
        'paint: on pixel is black');
      Check(Bmp.Canvas.Pixels[0 * 16 + 8, 0 * 16 + 8] = clWhite,
        'paint: off pixel is white');
      Check(Bmp.Canvas.Pixels[16, 8] = clSilver, 'paint: grid line is silver');
      Check(Bmp.Canvas.Pixels[0, 0] = clGray, 'paint: border is gray');
    finally
      Bmp.Free;
    end;

    Logger := TEventLogger.Create;
    try
      Grid.OnGridSizeChange := @Logger.GridSizeChanged;
      Grid.OnPixelChange := @Logger.PixelChanged;
      Grid.OnHistoryChange := @Logger.HistoryChanged;

      Grid.Columns := 10;
      Check(Logger.SizeEvents = 1, 'events: OnGridSizeChange');

      Logger.HistoryEvents := 0;
      Grid.ClickCell(2, 2, mbLeft);
      Check((Logger.PixelEvents = 1) and (Logger.LastCol = 2) and
        (Logger.LastRow = 2) and Logger.LastValue, 'events: OnPixelChange');
      Check(Logger.HistoryEvents = 1, 'events: OnHistoryChange');
    finally
      Grid.OnGridSizeChange := nil;
      Grid.OnPixelChange := nil;
      Grid.OnHistoryChange := nil;
      Logger.Free;
    end;

    Grid.SetGridSize(8, 8);
    Grid.ClearPixels(False);
    Grid.ClearHistory;
    Grid.Pixels[2, 3] := True;
    Check(Grid.CanUndo, 'undo: available after pixel change');
    Grid.Undo;
    Check(not Grid.Pixels[2, 3], 'undo: pixel change');
    Check(Grid.CanRedo, 'redo: available');
    Grid.Redo;
    Check(Grid.Pixels[2, 3], 'redo: pixel change');

    Grid.ClearPixels(False);
    Grid.ClearHistory;
    Grid.DragFromTo(2, 2, 4, 2);
    Check(Grid.CanUndo, 'undo: available after drag');
    Grid.Undo;
    Check(not (Grid.Pixels[2, 2] or Grid.Pixels[3, 2] or Grid.Pixels[4, 2]),
      'undo: whole drag stroke');
    Grid.Redo;
    Check(Grid.Pixels[2, 2] and Grid.Pixels[3, 2] and Grid.Pixels[4, 2],
      'redo: whole drag stroke');

    Grid.ClearHistory;
    Grid.Invert;
    Check(not Grid.Pixels[2, 2], 'invert: applied');
    Grid.Undo;
    Check(Grid.Pixels[2, 2], 'undo: invert');

    Grid.ClearHistory;
    Grid.ClearPixels(True);
    Check(Grid.Pixels[0, 0] and Grid.Pixels[2, 2], 'clear: fill on');
    Grid.Undo;
    Check(not Grid.Pixels[0, 0] and Grid.Pixels[2, 2], 'undo: clear');

    Grid.ClearPixels(False);
    Grid.SetGridSize(4, 3);
    Grid.ClearPixels(False);
    Grid.Pixels[1, 1] := True;
    Grid.ClearHistory;
    Grid.SetGridSize(6, 5);
    Check((Grid.Columns = 6) and (Grid.Rows = 5), 'resize: applied');
    Grid.Undo;
    Check((Grid.Columns = 4) and (Grid.Rows = 3) and Grid.Pixels[1, 1],
      'undo: resize');

    Grid.SetGridSize(8, 8);
    Grid.ClearPixels(False);
    Grid.ClearHistory;
    Grid.UndoLimit := 3;
    Grid.Pixels[0, 0] := True;
    Grid.Pixels[1, 0] := True;
    Grid.Pixels[2, 0] := True;
    Grid.Pixels[3, 0] := True;
    Grid.Pixels[4, 0] := True;
    Grid.Undo;
    Grid.Undo;
    Grid.Undo;
    Check(Grid.Pixels[0, 0] and Grid.Pixels[1, 0] and not Grid.Pixels[2, 0],
      'undo: limit keeps only recent steps');
    Check(not Grid.CanUndo, 'undo: limit exhausted');
    Grid.UndoLimit := 50;
    Grid.ClearHistory;

    Img := TXBMImage.Create(3, 2);
    Img.Name := 'loaded';
    Img.Pixels[1, 1] := True;
    FileName := IncludeTrailingPathDelimiter(GetTempDir) +
      'xbm_editor_grid.xbm';
    Img.SaveToFile(FileName);
    Img.Free;
    Grid.SetGridSize(8, 8);
    Grid.ClearPixels(False);
    Grid.ClearHistory;
    Grid.LoadFromFile(FileName);
    Check((Grid.Columns = 3) and (Grid.Rows = 2) and Grid.Pixels[1, 1],
      'grid: load from file');
    Grid.Undo;
    Check((Grid.Columns = 8) and (Grid.Rows = 8), 'grid: undo load');
    DeleteFile(FileName);

    Grid.SetGridSize(8, 8);
    Grid.ClearPixels(False);
    Grid.ClearHistory;
    Grid.SetActiveCell(0, 0);
    Check((Grid.ActiveCol = 0) and (Grid.ActiveRow = 0),
      'keyboard: initial cell');
    Grid.SendKey(VK_RIGHT);
    Check(Grid.ActiveCol = 1, 'keyboard: right');
    Grid.SendKey(VK_DOWN);
    Check(Grid.ActiveRow = 1, 'keyboard: down');
    Grid.SendKey(VK_SPACE);
    Check(Grid.Pixels[1, 1], 'keyboard: space toggles');
    Check(Grid.CanUndo, 'keyboard: space is undoable');
    Grid.Undo;
    Check(not Grid.Pixels[1, 1], 'keyboard: undo space');
    Grid.SendKey(VK_HOME);
    Check(Grid.ActiveCol = 0, 'keyboard: Home');
    Grid.SendKey(VK_END);
    Check(Grid.ActiveCol = 7, 'keyboard: End');
    Grid.SendKey(VK_LEFT);
    Check(Grid.ActiveCol = 6, 'keyboard: left');
    Grid.SetActiveCell(0, 0);
    Grid.SendKey(VK_LEFT);
    Grid.SendKey(VK_UP);
    Check((Grid.ActiveCol = 0) and (Grid.ActiveRow = 0), 'keyboard: bounds');

    Img := TXBMImage.Create(5, 5);
    Img.Pixels[1, 1] := True;
    PreviewControl := TTestPreview.Create(Form);
    try
      PreviewControl.Parent := Form;
      PreviewControl.SetBounds(0, 0, 16, 16);
      PreviewControl.Image := Img;
      Bmp := TBitmap.Create;
      try
        Bmp.SetSize(16, 16);
        PreviewControl.RenderTo(Bmp.Canvas);
        Check(Bmp.Canvas.Pixels[6, 6] = clBlack, 'preview: on pixel');
        Check(Bmp.Canvas.Pixels[8, 8] = clWhite, 'preview: off pixel');
        Check(Bmp.Canvas.Pixels[5, 5] = clWhite,
          'preview: border does not cover image');
        Check(Bmp.Canvas.Pixels[4, 4] = clGray, 'preview: border');
      finally
        Bmp.Free;
      end;
      PreviewControl.Image := nil;
    finally
      PreviewControl.Free;
    end;
    Img.Free;

    ExtImage := TXBMImage.Create(4, 4);
    Grid.Pixels[0, 0] := True;
    Check(Grid.CanUndo, 'bind: history before binding');
    Grid.Image := ExtImage;
    Check((Grid.Columns = 4) and (Grid.Rows = 4),
      'bind: grid size from external image');
    Check(not Grid.CanUndo, 'bind: history cleared');
    Grid.Pixels[1, 1] := True;
    Check(ExtImage.Pixels[1, 1], 'bind: grid edits external image');
    Grid.Image := nil;
    ExtImage.Free;
    Check(not Grid.Pixels[0, 0], 'bind: grid detached before image freed');
    Grid.Pixels[2, 2] := True;
    Check(Grid.Pixels[2, 2], 'bind: internal image after detach');
  finally
    Form.Free;
  end;

  if Failures > 0 then
  begin
    WriteLn('FAILURES: ', Failures);
    Halt(1);
  end;
  WriteLn('XBMTests: OK');
end.

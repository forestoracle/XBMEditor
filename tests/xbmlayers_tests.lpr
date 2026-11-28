program xbmlayers_tests;

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, Graphics, Classes, SysUtils, Types, XBMLayers, XBMLayersView;

type
  TChangeCounter = class
  public
    Count: Integer;
    procedure Changed(Sender: TObject);
  end;

  TTestView = class(TXBMCompositeView)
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

procedure TChangeCounter.Changed(Sender: TObject);
begin
  Inc(Count);
end;

procedure TTestView.RenderTo(ACanvas: TCanvas);
begin
  DrawTo(ACanvas);
end;

procedure TestLayersModel;
var
  Model, Copy: TXBMLayeredImage;
  Bottom, Top: TXBMLayer;
begin
  Model := TXBMLayeredImage.Create(8, 6);
  try
    Check((Model.Width = 8) and (Model.Height = 6), 'layers: canvas size');
    Check(Model.Layers.Count = 0, 'layers: empty at start');
    Check(Model.CompositeColorAt(0, 0) = Model.BackgroundColor,
      'layers: background color');

    Bottom := Model.AddLayer('Низ', clRed);
    Check((Bottom.Image.Width = 8) and (Bottom.Image.Height = 6),
      'layers: new layer matches canvas');
    Check(Bottom.Name = 'Низ', 'layers: layer name');
    Check(Bottom.Color = clRed, 'layers: layer color');
    Bottom.Image.SetPixel(1, 1, True);
    Check(Model.CompositeColorAt(1, 1) = clRed, 'layers: bottom pixel color');

    Top := Model.AddLayer('Верх', clBlue);
    Top.Image.SetPixel(1, 1, True);
    Check(Model.CompositeColorAt(1, 1) = clBlue, 'layers: top layer wins');

    Top.Visible := False;
    Check(Model.CompositeColorAt(1, 1) = clRed, 'layers: hidden layer ignored');
    Top.Visible := True;

    Model.MoveLayer(1, 0);
    Check(Model.CompositeColorAt(1, 1) = clRed, 'layers: move changes order');
    Model.MoveLayer(0, 1);
    Check(Model.CompositeColorAt(1, 1) = clBlue, 'layers: move back');

    Model.SetSize(10, 4);
    Check((Top.Image.Width = 10) and (Top.Image.Height = 4),
      'layers: canvas resize resizes layers');
    Check(Model.CompositeColorAt(1, 1) = clBlue, 'layers: resize keeps pixels');

    Top.OffsetX := 2;
    Top.OffsetY := 1;
    Check(Model.CompositeColorAt(3, 2) = clBlue, 'layers: offset');
    Check(Model.CompositeColorAt(1, 1) = clRed,
      'layers: bottom layer shows through');

    Model.BackgroundColor := clLime;
    Check(Model.CompositeColorAt(0, 0) = clLime, 'layers: background changed');

    Copy := TXBMLayeredImage.Create(1, 1);
    try
      Copy.Assign(Model);
      Check((Copy.Width = 10) and (Copy.Height = 4), 'layers: assign size');
      Check(Copy.Layers.Count = 2, 'layers: assign layer count');
      Check(Copy.Layers[0].Color = clRed, 'layers: assign bottom color');
      Check(Copy.Layers[1].Color = clBlue, 'layers: assign top color');
      Check(Copy.Layers[1].OffsetX = 2, 'layers: assign offset');
      Check(Copy.CompositeColorAt(3, 2) = clBlue, 'layers: assign pixels');
      Copy.Layers[1].Color := clFuchsia;
      Check(Model.Layers[1].Color = clBlue, 'layers: assign is deep');
    finally
      Copy.Free;
    end;

    Model.DeleteLayer(1);
    Check(Model.Layers.Count = 1, 'layers: delete');
    Check(Model.CompositeColorAt(1, 1) = clRed, 'layers: color after delete');

    Model.ClearLayers;
    Check(Model.Layers.Count = 0, 'layers: clear layers');
  finally
    Model.Free;
  end;
end;

procedure TestLayerEvents;
var
  Model: TXBMLayeredImage;
  Counter: TChangeCounter;
  Layer: TXBMLayer;
begin
  Counter := TChangeCounter.Create;
  Model := TXBMLayeredImage.Create(4, 4);
  try
    Model.AddChangeHandler(@Counter.Changed);

    Layer := Model.AddLayer('A', clRed);
    Check(Counter.Count = 1, 'events: add layer');

    Counter.Count := 0;
    Layer.Image.SetPixel(0, 0, True);
    Check(Counter.Count = 1, 'events: pixel changed');

    Counter.Count := 0;
    Layer.Color := clBlue;
    Check(Counter.Count = 1, 'events: color changed');

    Counter.Count := 0;
    Layer.Visible := False;
    Check(Counter.Count = 1, 'events: visibility changed');

    Counter.Count := 0;
    Layer.OffsetX := 1;
    Check(Counter.Count = 1, 'events: offset changed');

    Counter.Count := 0;
    Model.BeginUpdate;
    try
      Layer.Color := clGreen;
      Layer.Visible := True;
    finally
      Model.EndUpdate;
    end;
    Check(Counter.Count = 1, 'events: BeginUpdate batches changes');

    Counter.Count := 0;
    Model.MoveLayer(0, 0);
    Check(Counter.Count = 0, 'events: no change on same position');

    Model.RemoveChangeHandler(@Counter.Changed);
  finally
    Model.Free;
    Counter.Free;
  end;
end;

procedure TestBitmapRender;
var
  Model: TXBMLayeredImage;
  Bottom, Top: TXBMLayer;
  Bmp: TBitmap;
begin
  Model := TXBMLayeredImage.Create(3, 2);
  try
    Model.BackgroundColor := clWhite;
    Bottom := Model.AddLayer('B', clRed);
    Bottom.Image.SetPixel(0, 0, True);
    Bottom.Image.SetPixel(1, 0, True);
    Top := Model.AddLayer('T', clBlue);
    Top.Image.SetPixel(0, 0, True);

    Bmp := TBitmap.Create;
    try
      Model.RenderToBitmap(Bmp, 4);
      Check((Bmp.Width = 12) and (Bmp.Height = 8), 'bitmap: size with zoom');
      Check(Bmp.Canvas.Pixels[0, 0] = clBlue, 'bitmap: top layer');
      Check(Bmp.Canvas.Pixels[5, 2] = clRed, 'bitmap: lower layer');
      Check(Bmp.Canvas.Pixels[9, 2] = clWhite, 'bitmap: background');

      Bmp.SetSize(20, 20);
      Bmp.Canvas.Brush.Color := clBlack;
      Bmp.Canvas.FillRect(0, 0, 20, 20);
      Model.Render(Bmp.Canvas, 2, Point(4, 6));
      Check(Bmp.Canvas.Pixels[4, 6] = clBlue, 'bitmap: render origin');
      Check(Bmp.Canvas.Pixels[6, 6] = clRed,
        'bitmap: render origin second pixel');
      Check(Bmp.Canvas.Pixels[0, 0] = clBlack,
        'bitmap: render does not touch outside');
    finally
      Bmp.Free;
    end;
  finally
    Model.Free;
  end;
end;

procedure TestView;
var
  Form: TForm;
  View: TTestView;
  Model: TXBMLayeredImage;
  Layer: TXBMLayer;
  Bmp: TBitmap;
  R: TRect;
begin
  Form := TForm.CreateNew(nil);
  try
    Model := TXBMLayeredImage.Create(3, 2);
    try
      Model.BackgroundColor := clWhite;
      Layer := Model.AddLayer('A', clRed);
      Layer.Image.SetPixel(0, 0, True);
      Layer.Image.SetPixel(2, 1, True);

      View := TTestView.Create(Form);
      try
        View.Parent := Form;
        View.SetBounds(0, 0, 20, 14);
        View.Zoom := 4;
        View.LayeredImage := Model;

        R := View.ImageRect;
        Check((R.Left = 4) and (R.Top = 3) and (R.Right = 16) and
          (R.Bottom = 11), 'view: image rect centered');

        Bmp := TBitmap.Create;
        try
          Bmp.SetSize(20, 14);
          View.RenderTo(Bmp.Canvas);
          Check(Bmp.Canvas.Pixels[5, 4] = clRed, 'view: layer pixel');
          Check(Bmp.Canvas.Pixels[13, 8] = clRed, 'view: second layer pixel');
          Check(Bmp.Canvas.Pixels[9, 4] = clWhite, 'view: background');
          Check(Bmp.Canvas.Pixels[3, 2] = clGray, 'view: border');
          Check(Bmp.Canvas.Pixels[0, 0] = ColorToRGB(View.Color),
            'view: control background');

          Layer.Color := clGreen;
          View.RenderTo(Bmp.Canvas);
          Check(Bmp.Canvas.Pixels[5, 4] = clGreen,
            'view: updates after change');

          View.Checkerboard := True;
          View.CheckerSize := 2;
          View.RenderTo(Bmp.Canvas);
          Check(Bmp.Canvas.Pixels[9, 4] = clSilver,
            'view: checkerboard cell');
          Check(Bmp.Canvas.Pixels[5, 4] = clGreen,
            'view: checkerboard under image');
        finally
          Bmp.Free;
        end;

        View.LayeredImage := nil;
      finally
        View.Free;
      end;
    finally
      Model.Free;
    end;
  finally
    Form.Free;
  end;
end;

begin
  Application.Initialize;

  try
    TestLayersModel;
    TestLayerEvents;
    TestBitmapRender;
    TestView;
  except
    on E: Exception do
    begin
      WriteLn('EXCEPTION ', E.ClassName, ': ', E.Message);
      Flush(Output);
      Halt(2);
    end;
  end;

  if Failures > 0 then
  begin
    WriteLn('FAILURES: ', Failures);
    Halt(1);
  end;
  WriteLn('XBMLayers tests: OK');
end.

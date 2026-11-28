unit MainUnit;

{ Демонстрационное окно редактора XBM. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, Spin,
  ComCtrls, ExtCtrls, Menus, XBMGrid, XBMImage, XBMPView;

type
  { TMainForm }
  TMainForm = class(TForm)
    btnClear: TButton;
    btnInvert: TButton;
    btnOpen: TButton;
    btnRedo: TButton;
    btnSave: TButton;
    btnUndo: TButton;
    chkShowGrid: TCheckBox;
    edCellSize: TSpinEdit;
    edColumns: TSpinEdit;
    edRows: TSpinEdit;
    lblCellSize: TLabel;
    lblColumns: TLabel;
    lblPreview: TLabel;
    lblPreviewSize: TLabel;
    lblRows: TLabel;
    MainMenu: TMainMenu;
    miClear: TMenuItem;
    miEdit: TMenuItem;
    miExit: TMenuItem;
    miFile: TMenuItem;
    miInvert: TMenuItem;
    miOpen: TMenuItem;
    miRedo: TMenuItem;
    miSave: TMenuItem;
    miSaveAs: TMenuItem;
    miSepEdit: TMenuItem;
    miSepFile: TMenuItem;
    miUndo: TMenuItem;
    OpenDialog: TOpenDialog;
    PixelGrid: TXBMGrid;
    pnlPreview: TPanel;
    pnlTop: TPanel;
    Preview: TXBMPreview;
    SaveDialog: TSaveDialog;
    ScrollBox: TScrollBox;
    StatusBar: TStatusBar;
    procedure btnClearClick(Sender: TObject);
    procedure btnInvertClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnRedoClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnUndoClick(Sender: TObject);
    procedure chkShowGridChange(Sender: TObject);
    procedure edCellSizeChange(Sender: TObject);
    procedure edColumnsChange(Sender: TObject);
    procedure edRowsChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure miExitClick(Sender: TObject);
    procedure miSaveAsClick(Sender: TObject);
    procedure PixelGridGridSizeChange(Sender: TObject);
    procedure PixelGridHistoryChange(Sender: TObject);
    procedure PixelGridMouseLeave(Sender: TObject);
    procedure PixelGridMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure PixelGridPixelChange(Sender: TObject; ACol, ARow: Integer;
      AValue: Boolean);
  private
    FFileName: string;
    FUpdating: Boolean;
    procedure LoadXBMFile(const AFileName: string);
    procedure SaveXBMFile(const AFileName: string);
    procedure SaveCurrentFile;
    procedure ShowCellStatus(ACol, ARow: Integer);
    procedure ShowGridStatus;
    procedure SyncControlsFromGrid;
    procedure UpdateCaption;
    procedure UpdateEditState;
    procedure UpdatePreviewInfo;
  public
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

{ TMainForm }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  OpenDialog.Options := OpenDialog.Options + [ofFileMustExist];
  SaveDialog.Options := SaveDialog.Options + [ofOverwritePrompt];

  miOpen.ShortCut := ShortCut(Ord('O'), [ssCtrl]);
  miSave.ShortCut := ShortCut(Ord('S'), [ssCtrl]);
  miSaveAs.ShortCut := ShortCut(Ord('S'), [ssCtrl, ssShift]);
  miUndo.ShortCut := ShortCut(Ord('Z'), [ssCtrl]);
  miRedo.ShortCut := ShortCut(Ord('Y'), [ssCtrl]);
  miInvert.ShortCut := ShortCut(Ord('I'), [ssCtrl]);

  Preview.Image := PixelGrid.Image;
  SyncControlsFromGrid;
  UpdateCaption;
  UpdateEditState;
  UpdatePreviewInfo;
  ShowGridStatus;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  { Панель предпросмотра не владеет изображением сетки. }
  Preview.Image := nil;
end;

procedure TMainForm.SyncControlsFromGrid;
begin
  FUpdating := True;
  try
    edColumns.Value := PixelGrid.Columns;
    edRows.Value := PixelGrid.Rows;
    edCellSize.Value := PixelGrid.CellSize;
    chkShowGrid.Checked := PixelGrid.ShowGrid;
  finally
    FUpdating := False;
  end;
end;

procedure TMainForm.UpdateCaption;
begin
  if FFileName = '' then
    Caption := 'XBM Editor'
  else
    Caption := 'XBM Editor — ' + ExtractFileName(FFileName);
end;

procedure TMainForm.UpdateEditState;
begin
  btnUndo.Enabled := PixelGrid.CanUndo;
  btnRedo.Enabled := PixelGrid.CanRedo;
  miUndo.Enabled := btnUndo.Enabled;
  miRedo.Enabled := btnRedo.Enabled;
end;

procedure TMainForm.UpdatePreviewInfo;
begin
  lblPreviewSize.Caption := Format('%d x %d px',
    [PixelGrid.Columns, PixelGrid.Rows]);
end;

procedure TMainForm.ShowGridStatus;
begin
  StatusBar.SimpleText := Format(
    'Размер: %d x %d, масштаб: %d px. ЛКМ — переключить, ПКМ — стереть, ' +
    'стрелки — курсор, Пробел — переключить.',
    [PixelGrid.Columns, PixelGrid.Rows, PixelGrid.CellSize]);
end;

procedure TMainForm.ShowCellStatus(ACol, ARow: Integer);
var
  StateText: string;
begin
  if PixelGrid.Pixels[ACol, ARow] then
    StateText := 'включён'
  else
    StateText := 'выключен';
  StatusBar.SimpleText := Format('Столбец: %d, строка: %d — пиксель %s',
    [ACol, ARow, StateText]);
end;

procedure TMainForm.edColumnsChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  PixelGrid.Columns := edColumns.Value;
end;

procedure TMainForm.edRowsChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  PixelGrid.Rows := edRows.Value;
end;

procedure TMainForm.edCellSizeChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  PixelGrid.CellSize := edCellSize.Value;
end;

procedure TMainForm.chkShowGridChange(Sender: TObject);
begin
  if FUpdating then
    Exit;
  PixelGrid.ShowGrid := chkShowGrid.Checked;
end;

procedure TMainForm.btnClearClick(Sender: TObject);
begin
  PixelGrid.ClearPixels(False);
  UpdateEditState;
  ShowGridStatus;
end;

procedure TMainForm.btnInvertClick(Sender: TObject);
begin
  PixelGrid.Invert;
  UpdateEditState;
  ShowGridStatus;
end;

procedure TMainForm.btnUndoClick(Sender: TObject);
begin
  PixelGrid.Undo;
  UpdateEditState;
  StatusBar.SimpleText := 'Отменено последнее изменение';
end;

procedure TMainForm.btnRedoClick(Sender: TObject);
begin
  PixelGrid.Redo;
  UpdateEditState;
  StatusBar.SimpleText := 'Изменение повторено';
end;

procedure TMainForm.btnOpenClick(Sender: TObject);
begin
  if FFileName <> '' then
    OpenDialog.FileName := FFileName;
  if OpenDialog.Execute then
    LoadXBMFile(OpenDialog.FileName);
end;

procedure TMainForm.btnSaveClick(Sender: TObject);
begin
  SaveCurrentFile;
end;

procedure TMainForm.miSaveAsClick(Sender: TObject);
begin
  if FFileName <> '' then
    SaveDialog.FileName := ExtractFileName(FFileName);
  if SaveDialog.Execute then
    SaveXBMFile(SaveDialog.FileName);
end;

procedure TMainForm.miExitClick(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.LoadXBMFile(const AFileName: string);
begin
  try
    PixelGrid.LoadFromFile(AFileName);
  except
    on E: Exception do
    begin
      MessageDlg('Не удалось открыть XBM-файл:' + LineEnding + E.Message,
        mtError, [mbOK], 0);
      Exit;
    end;
  end;

  FFileName := AFileName;
  SyncControlsFromGrid;
  UpdateCaption;
  UpdateEditState;
  UpdatePreviewInfo;
  StatusBar.SimpleText := 'Открыт файл: ' + ExtractFileName(AFileName);
end;

procedure TMainForm.SaveXBMFile(const AFileName: string);
begin
  if Trim(PixelGrid.Image.Name) = '' then
    PixelGrid.Image.Name := ChangeFileExt(ExtractFileName(AFileName), '');
  try
    PixelGrid.SaveToFile(AFileName);
  except
    on E: Exception do
    begin
      MessageDlg('Не удалось сохранить XBM-файл:' + LineEnding + E.Message,
        mtError, [mbOK], 0);
      Exit;
    end;
  end;

  FFileName := AFileName;
  UpdateCaption;
  StatusBar.SimpleText := 'Сохранено: ' + ExtractFileName(AFileName);
end;

procedure TMainForm.SaveCurrentFile;
begin
  if FFileName = '' then
    miSaveAsClick(nil)
  else
    SaveXBMFile(FFileName);
end;

procedure TMainForm.PixelGridGridSizeChange(Sender: TObject);
begin
  SyncControlsFromGrid;
  UpdatePreviewInfo;
  UpdateEditState;
  ShowGridStatus;
end;

procedure TMainForm.PixelGridHistoryChange(Sender: TObject);
begin
  UpdateEditState;
end;

procedure TMainForm.PixelGridPixelChange(Sender: TObject; ACol, ARow: Integer;
  AValue: Boolean);
begin
  ShowCellStatus(ACol, ARow);
end;

procedure TMainForm.PixelGridMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  Col, Row: Integer;
begin
  if PixelGrid.CellAt(X, Y, Col, Row) then
    ShowCellStatus(Col, Row)
  else
    ShowGridStatus;
end;

procedure TMainForm.PixelGridMouseLeave(Sender: TObject);
begin
  ShowGridStatus;
end;

end.

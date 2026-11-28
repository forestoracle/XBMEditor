unit XBMImage;

{ Модель монохромного изображения XBM.

  Каждый пиксель хранится в отдельном байте динамического массива
  (0 — пиксель выключен, <> 0 — включён). Такое представление удобнее
  упакованных битов XBM для интерактивного редактора; упаковка в биты
  выполняется при сохранении файла (следующий этап развития проекта). }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Math, StrUtils, LazMethodList;

const
  { Размер изображения, создаваемого по умолчанию. }
  XBMDefaultWidth = 16;
  XBMDefaultHeight = 16;

  { Ограничения, защищающие от случайного выделения гигантских буферов. }
  XBMMaxDimension = 8192;
  XBMMaxPixelCount = 16 * 1024 * 1024;

type
  { Ошибка при работе с изображением (например, неверные координаты). }
  EXBMImageError = class(Exception);

  { TXBMImage — монохромное изображение в формате XBM. }
  TXBMImage = class(TPersistent)
  private
    FBits: array of Byte;
    FChangeHandlers: TMethodList;
    FComment: string;
    FHeight: Integer;
    FName: string;
    FOnChange: TNotifyEvent;
    FWidth: Integer;
    function GetPixels(ACol, ARow: Integer): Boolean;
    function SanitizedXBMName: string;
    procedure SetComment(AValue: string);
    procedure SetHeight(AValue: Integer);
    procedure SetName(AValue: string);
    procedure SetPixels(ACol, ARow: Integer; AValue: Boolean);
    procedure SetWidth(AValue: Integer);
  protected
    { Вызывается после любого изменения изображения. }
    procedure Changed; virtual;
  public
    constructor Create; overload;
    constructor Create(AWidth, AHeight: Integer); overload;
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;

    { Изменяет размер, сохраняя содержимое в левом верхнем углу. }
    procedure SetSize(AWidth, AHeight: Integer);

    procedure Clear(AValue: Boolean = False);
    procedure Invert;

    { Переключает пиксель и возвращает его новое значение. }
    function TogglePixel(ACol, ARow: Integer): Boolean;

    function IsEmpty: Boolean;
    function IsFull: Boolean;
    function Clone: TXBMImage;

    { Подписка на изменения. В отличие от OnChange, обработчиков может быть
      несколько (например, сетка и панель предпросмотра). }
    procedure AddChangeHandler(const AMethod: TNotifyEvent);
    procedure RemoveChangeHandler(const AMethod: TNotifyEvent);

    function IsValidPixel(ACol, ARow: Integer): Boolean; inline;

    { Читает пиксель с проверкой границ (при ошибке возбуждает исключение). }
    function GetPixel(ACol, ARow: Integer): Boolean;

    { Записывает пиксель с проверкой границ (при ошибке возбуждает исключение). }
    procedure SetPixel(ACol, ARow: Integer; AValue: Boolean);

    { Быстрое чтение пикселя БЕЗ проверки границ — для отрисовки сетки. }
    function GetBit(ACol, ARow: Integer): Boolean; inline;

    { Формат XBM: текст C-исходника с #define и упакованным массивом битов. }
    function ToXBM: string;
    procedure LoadFromXBM(const AText: string);
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);

    property Pixels[ACol, ARow: Integer]: Boolean read GetPixels write SetPixels;
  published
    property Width: Integer read FWidth write SetWidth;
    property Height: Integer read FHeight write SetHeight;
    property Name: string read FName write SetName;
    property Comment: string read FComment write SetComment;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

{ Вспомогательные функции разбора XBM }

function IsIdentChar(C: Char): Boolean; inline;
begin
  Result := C in ['a'..'z', 'A'..'Z', '0'..'9', '_'];
end;

function NormalizeWhitespace(const S: string): string;
var
  I: Integer;
  InSpace: Boolean;
begin
  Result := '';
  InSpace := False;
  for I := 1 to Length(S) do
    if S[I] in [' ', #9, #10, #13] then
    begin
      if (not InSpace) and (Result <> '') then
      begin
        Result := Result + ' ';
        InSpace := True;
      end;
    end
    else
    begin
      Result := Result + S[I];
      InSpace := False;
    end;
  Result := Trim(Result);
end;

function EndsWithNoCase(const S, ASuffix: string): Boolean;
begin
  Result := (Length(S) >= Length(ASuffix)) and
    SameText(Copy(S, Length(S) - Length(ASuffix) + 1, Length(ASuffix)), ASuffix);
end;

{ Удаляет комментарии /* */ и //, попутно запоминая первый блочный комментарий. }
function StripXBMComments(const AText: string; out AFirstComment: string): string;
var
  I, Len, CommentStart: Integer;
  InBlock: Boolean;
begin
  Result := '';
  AFirstComment := '';
  InBlock := False;
  CommentStart := 0;
  Len := Length(AText);
  I := 1;
  while I <= Len do
  begin
    if InBlock then
    begin
      if (AText[I] = '*') and (I < Len) and (AText[I + 1] = '/') then
      begin
        InBlock := False;
        if (AFirstComment = '') and (CommentStart > 0) then
          AFirstComment := NormalizeWhitespace(
            Copy(AText, CommentStart, I - CommentStart));
        Inc(I, 2);
      end
      else
        Inc(I);
    end
    else if (AText[I] = '/') and (I < Len) and (AText[I + 1] = '*') then
    begin
      InBlock := True;
      CommentStart := I + 2;
      Inc(I, 2);
    end
    else if (AText[I] = '/') and (I < Len) and (AText[I + 1] = '/') then
    begin
      while (I <= Len) and not (AText[I] in [#10, #13]) do
        Inc(I);
    end
    else
    begin
      Result := Result + AText[I];
      Inc(I);
    end;
  end;
end;

{ Собирает #define <name>_width / <name>_height в списки Name=Value. }
procedure ParseXBMDefines(const AText: string; AWidths, AHeights: TStringList);
var
  Lines: TStringList;
  I, P, TokenEnd: Integer;
  Line, Directive, Ident, ValueText, BaseName: string;
  Value: Integer;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if (Line = '') or (Line[1] <> '#') then
        Continue;

      P := 2;
      while (P <= Length(Line)) and (Line[P] in [' ', #9]) do
        Inc(P);
      Directive := '';
      while (P <= Length(Line)) and (Line[P] in ['a'..'z', 'A'..'Z']) do
      begin
        Directive := Directive + Line[P];
        Inc(P);
      end;
      if not SameText(Directive, 'define') then
        Continue;

      while (P <= Length(Line)) and (Line[P] in [' ', #9]) do
        Inc(P);
      Ident := '';
      while (P <= Length(Line)) and IsIdentChar(Line[P]) do
      begin
        Ident := Ident + Line[P];
        Inc(P);
      end;
      if Ident = '' then
        Continue;

      ValueText := Trim(Copy(Line, P, MaxInt));
      TokenEnd := 1;
      while (TokenEnd <= Length(ValueText)) and
            (ValueText[TokenEnd] in ['+', '-', '0'..'9']) do
        Inc(TokenEnd);
      ValueText := Copy(ValueText, 1, TokenEnd - 1);
      if (ValueText = '') or (ValueText = '+') or (ValueText = '-') then
        Continue;
      Value := StrToIntDef(ValueText, -1);
      if Value < 1 then
        Continue;

      if EndsWithNoCase(Ident, '_width') then
      begin
        BaseName := Copy(Ident, 1, Length(Ident) - Length('_width'));
        if BaseName <> '' then
          AWidths.Values[BaseName] := IntToStr(Value);
      end
      else if EndsWithNoCase(Ident, '_height') then
      begin
        BaseName := Copy(Ident, 1, Length(Ident) - Length('_height'));
        if BaseName <> '' then
          AHeights.Values[BaseName] := IntToStr(Value);
      end;
    end;
  finally
    Lines.Free;
  end;
end;

{ Ищет объявление массива <name>_bits и возвращает имя и содержимое фигурных скобок. }
function FindXBMImageData(const AText: string; out ABitsName,
  ABytesText: string): Boolean;
var
  LowerText: string;
  P, NameStart, NameEnd, Q, R: Integer;
begin
  Result := False;
  ABitsName := '';
  ABytesText := '';
  LowerText := LowerCase(AText);
  P := 1;
  while True do
  begin
    P := PosEx('_bits', LowerText, P);
    if P = 0 then
      Exit;

    if (P + 5 <= Length(LowerText)) and IsIdentChar(LowerText[P + 5]) then
    begin
      Inc(P, 5);
      Continue;
    end;

    NameEnd := P - 1;
    NameStart := NameEnd;
    while (NameStart > 1) and IsIdentChar(LowerText[NameStart - 1]) do
      Dec(NameStart);
    if (NameStart < 1) or (NameEnd < NameStart) then
    begin
      Inc(P, 5);
      Continue;
    end;

    Q := P + 5;
    while (Q <= Length(AText)) and (AText[Q] <> '{') and (AText[Q] <> ';') do
      Inc(Q);
    if (Q > Length(AText)) or (AText[Q] <> '{') then
    begin
      Inc(P, 5);
      Continue;
    end;

    R := Q + 1;
    while (R <= Length(AText)) and (AText[R] <> '}') do
      Inc(R);
    if R > Length(AText) then
      raise EXBMImageError.Create('В XBM не закрыт массив битов (нет "}")');

    ABitsName := Copy(AText, NameStart, NameEnd - NameStart + 1);
    ABytesText := Copy(AText, Q + 1, R - Q - 1);
    Result := True;
    Exit;
  end;
end;

{ Разбирает список байтов вида 0x00, 0x1f, ... }
function ParseXBMBytes(const S: string): TBytes;
var
  I, Len, Value: Integer;
  C: Char;
  Token: string;
begin
  Result := nil;
  Len := Length(S);
  I := 1;
  while I <= Len do
  begin
    C := S[I];
    if C in [' ', #9, #10, #13, ','] then
    begin
      Inc(I);
      Continue;
    end;

    if (C = '0') and (I < Len) and (S[I + 1] in ['x', 'X']) then
    begin
      Inc(I, 2);
      Token := '';
      while (I <= Len) and (S[I] in ['0'..'9', 'a'..'f', 'A'..'F']) do
      begin
        Token := Token + S[I];
        Inc(I);
      end;
      if Token = '' then
        raise EXBMImageError.Create('Пустое шестнадцатеричное число в массиве битов');
      Value := StrToInt('$' + Token);
    end
    else if C in ['0'..'9'] then
    begin
      Token := '';
      while (I <= Len) and (S[I] in ['0'..'9']) do
      begin
        Token := Token + S[I];
        Inc(I);
      end;
      Value := StrToInt(Token);
    end
    else
      raise EXBMImageError.CreateFmt(
        'Неожиданный символ "%s" в массиве битов', [C]);

    if (Value < 0) or (Value > 255) then
      raise EXBMImageError.CreateFmt(
        'Значение байта вне диапазона 0..255: %d', [Value]);

    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Byte(Value);
  end;
end;

{ TXBMImage }

constructor TXBMImage.Create;
begin
  inherited Create;
  SetSize(XBMDefaultWidth, XBMDefaultHeight);
end;

constructor TXBMImage.Create(AWidth, AHeight: Integer);
begin
  inherited Create;
  SetSize(AWidth, AHeight);
end;

destructor TXBMImage.Destroy;
begin
  FChangeHandlers.Free;
  inherited Destroy;
end;

procedure TXBMImage.AddChangeHandler(const AMethod: TNotifyEvent);
begin
  if FChangeHandlers = nil then
    FChangeHandlers := TMethodList.Create;
  FChangeHandlers.Add(TMethod(AMethod));
end;

procedure TXBMImage.RemoveChangeHandler(const AMethod: TNotifyEvent);
begin
  if FChangeHandlers <> nil then
    FChangeHandlers.Remove(TMethod(AMethod));
end;

procedure TXBMImage.Changed;
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
  if FChangeHandlers <> nil then
    FChangeHandlers.CallNotifyEvents(Self);
end;

procedure TXBMImage.SetWidth(AValue: Integer);
begin
  SetSize(AValue, FHeight);
end;

procedure TXBMImage.SetHeight(AValue: Integer);
begin
  SetSize(FWidth, AValue);
end;

procedure TXBMImage.SetSize(AWidth, AHeight: Integer);
var
  NewBits: array of Byte;
  Col, Row, CopyWidth, CopyHeight: Integer;
begin
  if AWidth < 1 then
    AWidth := 1;
  if AHeight < 1 then
    AHeight := 1;

  if (AWidth > XBMMaxDimension) or (AHeight > XBMMaxDimension) or
     (Int64(AWidth) * AHeight > XBMMaxPixelCount) then
    raise EXBMImageError.CreateFmt(
      'Слишком большой размер изображения: %d x %d', [AWidth, AHeight]);

  if (AWidth = FWidth) and (AHeight = FHeight) then
    Exit;

  NewBits := nil;
  SetLength(NewBits, AWidth * AHeight);
  CopyWidth := Min(FWidth, AWidth);
  CopyHeight := Min(FHeight, AHeight);
  for Row := 0 to CopyHeight - 1 do
    for Col := 0 to CopyWidth - 1 do
      NewBits[Row * AWidth + Col] := FBits[Row * FWidth + Col];

  FBits := NewBits;
  FWidth := AWidth;
  FHeight := AHeight;
  Changed;
end;

procedure TXBMImage.SetName(AValue: string);
begin
  if FName = AValue then
    Exit;
  FName := AValue;
  Changed;
end;

procedure TXBMImage.SetComment(AValue: string);
begin
  if FComment = AValue then
    Exit;
  FComment := AValue;
  Changed;
end;

procedure TXBMImage.Assign(Source: TPersistent);
var
  Src: TXBMImage;
begin
  if Source = Self then
    Exit;
  if Source is TXBMImage then
  begin
    Src := TXBMImage(Source);
    FWidth := Src.FWidth;
    FHeight := Src.FHeight;
    FName := Src.FName;
    FComment := Src.FComment;
    FBits := Copy(Src.FBits);
    Changed;
  end
  else
    inherited Assign(Source);
end;

procedure TXBMImage.Clear(AValue: Boolean);
var
  I: Integer;
  NewBit: Byte;
  AnyChanged: Boolean;
begin
  if AValue then
    NewBit := 1
  else
    NewBit := 0;

  AnyChanged := False;
  for I := 0 to High(FBits) do
    if FBits[I] <> NewBit then
    begin
      FBits[I] := NewBit;
      AnyChanged := True;
    end;

  if AnyChanged then
    Changed;
end;

procedure TXBMImage.Invert;
var
  I: Integer;
begin
  for I := 0 to High(FBits) do
    if FBits[I] = 0 then
      FBits[I] := 1
    else
      FBits[I] := 0;
  Changed;
end;

function TXBMImage.TogglePixel(ACol, ARow: Integer): Boolean;
begin
  Result := not GetPixel(ACol, ARow);
  SetPixel(ACol, ARow, Result);
end;

function TXBMImage.IsEmpty: Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FBits) do
    if FBits[I] <> 0 then
      Exit(False);
  Result := True;
end;

function TXBMImage.IsFull: Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FBits) do
    if FBits[I] = 0 then
      Exit(False);
  Result := True;
end;

function TXBMImage.Clone: TXBMImage;
begin
  Result := TXBMImage.Create(1, 1);
  try
    Result.Assign(Self);
  except
    Result.Free;
    raise;
  end;
end;

function TXBMImage.IsValidPixel(ACol, ARow: Integer): Boolean;
begin
  Result := (ACol >= 0) and (ACol < FWidth) and
            (ARow >= 0) and (ARow < FHeight);
end;

function TXBMImage.GetPixel(ACol, ARow: Integer): Boolean;
begin
  if not IsValidPixel(ACol, ARow) then
    raise EXBMImageError.CreateFmt(
      'Пиксель (%d, %d) вне изображения %d x %d',
      [ACol, ARow, FWidth, FHeight]);
  Result := FBits[ARow * FWidth + ACol] <> 0;
end;

procedure TXBMImage.SetPixel(ACol, ARow: Integer; AValue: Boolean);
var
  Index: Integer;
  NewBit: Byte;
begin
  if not IsValidPixel(ACol, ARow) then
    raise EXBMImageError.CreateFmt(
      'Пиксель (%d, %d) вне изображения %d x %d',
      [ACol, ARow, FWidth, FHeight]);

  if AValue then
    NewBit := 1
  else
    NewBit := 0;

  Index := ARow * FWidth + ACol;
  if FBits[Index] = NewBit then
    Exit;

  FBits[Index] := NewBit;
  Changed;
end;

function TXBMImage.GetBit(ACol, ARow: Integer): Boolean;
begin
  Result := FBits[ARow * FWidth + ACol] <> 0;
end;

function TXBMImage.GetPixels(ACol, ARow: Integer): Boolean;
begin
  Result := GetPixel(ACol, ARow);
end;

procedure TXBMImage.SetPixels(ACol, ARow: Integer; AValue: Boolean);
begin
  SetPixel(ACol, ARow, AValue);
end;

function TXBMImage.SanitizedXBMName: string;
var
  I: Integer;
begin
  Result := Trim(FName);
  if Result = '' then
    Result := 'xbm_image';
  for I := 1 to Length(Result) do
    if not IsIdentChar(Result[I]) then
      Result[I] := '_';
  if Result[1] in ['0'..'9'] then
    Result := 'xbm_' + Result;
end;

function TXBMImage.ToXBM: string;
var
  Lines: TStringList;
  Id, CommentText, Line: string;
  Bytes: array of Byte;
  BytesPerRow, Row, Col, I, ByteIndex: Integer;
begin
  Id := SanitizedXBMName;
  BytesPerRow := (FWidth + 7) div 8;
  Bytes := nil;
  SetLength(Bytes, BytesPerRow * FHeight);
  for Row := 0 to FHeight - 1 do
    for Col := 0 to FWidth - 1 do
      if GetBit(Col, Row) then
      begin
        ByteIndex := Row * BytesPerRow + Col div 8;
        Bytes[ByteIndex] := Bytes[ByteIndex] or Byte(1 shl (Col mod 8));
      end;

  Lines := TStringList.Create;
  try
    CommentText := NormalizeWhitespace(FComment);
    if CommentText <> '' then
    begin
      CommentText := StringReplace(CommentText, '*/', '* /', [rfReplaceAll]);
      Lines.Add('/* ' + CommentText + ' */');
    end;
    Lines.Add(Format('#define %s_width %d', [Id, FWidth]));
    Lines.Add(Format('#define %s_height %d', [Id, FHeight]));
    Lines.Add(Format('static unsigned char %s_bits[] = {', [Id]));
    Line := '  ';
    for I := 0 to High(Bytes) do
    begin
      Line := Line + '0x' + LowerCase(IntToHex(Bytes[I], 2));
      if I < High(Bytes) then
        Line := Line + ', ';
      if ((I + 1) mod 12 = 0) or (I = High(Bytes)) then
      begin
        Lines.Add(Line);
        Line := '  ';
      end;
    end;
    Lines.Add('};');
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TXBMImage.LoadFromXBM(const AText: string);
var
  CleanText, FirstComment, BitsName, BytesText: string;
  Widths, Heights: TStringList;
  ParsedBytes: TBytes;
  NewBits: array of Byte;
  W, H, BytesPerRow, NeededBytes, Row, Col, ByteIndex: Integer;
begin
  CleanText := StripXBMComments(AText, FirstComment);
  Widths := TStringList.Create;
  Heights := TStringList.Create;
  try
    ParseXBMDefines(CleanText, Widths, Heights);

    if not FindXBMImageData(CleanText, BitsName, BytesText) then
      raise EXBMImageError.Create(
        'В XBM не найден массив битов (<name>_bits)');

    if not TryStrToInt(Widths.Values[BitsName], W) then
      if Widths.Count = 1 then
        W := StrToIntDef(Widths.ValueFromIndex[0], -1)
      else
        W := -1;
    if not TryStrToInt(Heights.Values[BitsName], H) then
      if Heights.Count = 1 then
        H := StrToIntDef(Heights.ValueFromIndex[0], -1)
      else
        H := -1;

    if (W < 1) or (H < 1) then
      raise EXBMImageError.CreateFmt(
        'В XBM не найдены размеры изображения "%s"', [BitsName]);
    if (W > XBMMaxDimension) or (H > XBMMaxDimension) or
       (Int64(W) * H > XBMMaxPixelCount) then
      raise EXBMImageError.CreateFmt(
        'Слишком большой размер изображения в XBM: %d x %d', [W, H]);

    BytesPerRow := (W + 7) div 8;
    NeededBytes := BytesPerRow * H;
    ParsedBytes := ParseXBMBytes(BytesText);
    if Length(ParsedBytes) < NeededBytes then
      raise EXBMImageError.CreateFmt(
        'Массив %s_bits слишком короткий: нужно %d байт, найдено %d',
        [BitsName, NeededBytes, Length(ParsedBytes)]);

    NewBits := nil;
    SetLength(NewBits, W * H);
    for Row := 0 to H - 1 do
      for Col := 0 to W - 1 do
      begin
        ByteIndex := Row * BytesPerRow + Col div 8;
        if (ParsedBytes[ByteIndex] and (1 shl (Col mod 8))) <> 0 then
          NewBits[Row * W + Col] := 1;
      end;

    FBits := NewBits;
    FWidth := W;
    FHeight := H;
    FName := BitsName;
    FComment := FirstComment;
    Changed;
  finally
    Widths.Free;
    Heights.Free;
  end;
end;

procedure TXBMImage.LoadFromFile(const AFileName: string);
var
  Stream: TFileStream;
  Data: RawByteString;
begin
  Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    Data := '';
    SetLength(Data, Stream.Size);
    if Length(Data) > 0 then
      Stream.ReadBuffer(Data[1], Length(Data));
  finally
    Stream.Free;
  end;

  { Пропускаем BOM UTF-8, если он есть. }
  if (Length(Data) >= 3) and (Data[1] = #$EF) and (Data[2] = #$BB) and
     (Data[3] = #$BF) then
    Delete(Data, 1, 3);

  LoadFromXBM(Data);
end;

procedure TXBMImage.SaveToFile(const AFileName: string);
var
  Stream: TFileStream;
  Text: string;
begin
  Text := ToXBM;
  Stream := TFileStream.Create(AFileName, fmCreate);
  try
    if Text <> '' then
      Stream.WriteBuffer(Text[1], Length(Text));
  finally
    Stream.Free;
  end;
end;

end.

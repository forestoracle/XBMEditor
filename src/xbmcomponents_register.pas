unit XBMComponents_Register;

{ Регистрация компонентов XBM Editor на палитре Lazarus. }

{$mode objfpc}{$H+}

interface

uses
  Classes, XBMGrid, XBMPView;

procedure Register;

implementation

procedure Register;
begin
  RegisterComponents('XBM', [TXBMGrid, TXBMPreview]);
end;

end.

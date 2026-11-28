unit XBMComponents_Register;

{ Регистрация компонентов XBM Editor на палитре Lazarus. }

{$mode objfpc}{$H+}

interface

uses
  Classes, XBMGrid, XBMPView, XBMLayersView;

procedure Register;

implementation

procedure Register;
begin
  RegisterComponents('XBM', [TXBMGrid, TXBMPreview, TXBMCompositeView]);
end;

end.

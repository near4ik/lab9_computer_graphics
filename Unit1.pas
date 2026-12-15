unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls,
  StdCtrls, LCLIntf, LCLType, Math, ClipAlgorithms;

type
  TSegment = record
    X1, Y1, X2, Y2: Integer;   // исходные (введённые) координаты отрезка
    Visible: Boolean;          // виден ли отрезок после отсечения
    CX1, CY1, CX2, CY2: real;  // координаты видимой части после отсечения
  end;

  { TForm1 }

  TForm1 = class(TForm)
    PaintBox1: TPaintBox;
    ButtonClip: TButton;
    ButtonClear: TButton;
    EditWinLeft: TEdit;
    EditWinTop: TEdit;
    EditWinRight: TEdit;
    EditWinBottom: TEdit;
    Label1: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    PaintBoxLegend: TPaintBox;
    RadioGroupAlgorithm: TRadioGroup;
    procedure FormCreate(Sender: TObject);
    procedure PaintBox1Paint(Sender: TObject);
    procedure PaintBoxLegendPaint(Sender: TObject);
    procedure PaintBox1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ButtonClipClick(Sender: TObject);
    procedure ButtonClearClick(Sender: TObject);
    procedure RadioGroupAlgorithmClick(Sender: TObject);
  private
    Segments: array of TSegment;
    HasFirstPoint: Boolean;
    FirstX, FirstY: Integer;
    ClippingDone: Boolean;
    function GetWindowRect(out xmin, ymin, xmax, ymax: Integer): Boolean;
  public
    // Рисует сцену (окно, исходные отрезки, результат отсечения)
    // на любом холсте
    procedure DrawScene(cnv: TCanvas; W, H: Integer);
  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

{ TForm1 }

procedure TForm1.FormCreate(Sender: TObject);
begin
  EditWinLeft.Text := '100';
  EditWinTop.Text := '80';
  EditWinRight.Text := '380';
  EditWinBottom.Text := '280';
  RadioGroupAlgorithm.ItemIndex := 0;
  HasFirstPoint := False;
  ClippingDone := False;
  SetLength(Segments, 0);
end;

function TForm1.GetWindowRect(out xmin, ymin, xmax, ymax: Integer): Boolean;
var
  a, b, c, d: Integer;
begin
  if not TryStrToInt(Trim(EditWinLeft.Text), a) then a := 100;
  if not TryStrToInt(Trim(EditWinTop.Text), b) then b := 80;
  if not TryStrToInt(Trim(EditWinRight.Text), c) then c := 380;
  if not TryStrToInt(Trim(EditWinBottom.Text), d) then d := 280;
  xmin := Min(a, c);
  xmax := Max(a, c);
  ymin := Min(b, d);
  ymax := Max(b, d);
  Result := True;
end;

// ---------------------------------------------------------------------
// Отрисовка: окно отсечения, все введённые отрезки (серым пунктиром),
// а после нажатия "Отсечь" поверх них - видимые части (зелёным).
// ---------------------------------------------------------------------
procedure TForm1.DrawScene(cnv: TCanvas; W, H: Integer);
var
  xmin, ymin, xmax, ymax: Integer;
  i: Integer;
begin
  cnv.Brush.Style := bsSolid;
  cnv.Brush.Color := RGB(255, 255, 255);
  cnv.FillRect(0, 0, W, H);

  GetWindowRect(xmin, ymin, xmax, ymax);
  cnv.Brush.Style := bsClear;
  cnv.Pen.Style := psSolid;
  cnv.Pen.Width := 2;
  cnv.Pen.Color := RGB(0, 90, 200);
  cnv.Rectangle(xmin, ymin, xmax, ymax);
  cnv.Pen.Width := 1;

  for i := 0 to High(Segments) do
  begin
    // исходный отрезок целиком - серым пунктиром
    cnv.Pen.Style := psDash;
    cnv.Pen.Color := RGB(160, 160, 160);
    cnv.Line(Segments[i].X1, Segments[i].Y1, Segments[i].X2, Segments[i].Y2);

    if ClippingDone and Segments[i].Visible then
    begin
      // видимая после отсечения часть - зелёным, толще
      cnv.Pen.Style := psSolid;
      cnv.Pen.Color := RGB(0, 170, 0);
      cnv.Pen.Width := 3;
      cnv.Line(round(Segments[i].CX1), round(Segments[i].CY1),
               round(Segments[i].CX2), round(Segments[i].CY2));
      cnv.Pen.Width := 1;
    end;
  end;

  // точка первого клика, ожидающая второй клик
  if HasFirstPoint then
  begin
    cnv.Pen.Style := psSolid;
    cnv.Brush.Style := bsSolid;
    cnv.Brush.Color := RGB(220, 0, 0);
    cnv.Ellipse(FirstX - 3, FirstY - 3, FirstX + 3, FirstY + 3);
    cnv.Brush.Style := bsClear;
  end;

  // название алгоритма, выбранного переключателем
  cnv.Pen.Style := psSolid;
  cnv.Font.Color := RGB(90, 90, 90);
  cnv.Font.Style := [];
  cnv.Font.Size := 9;
  cnv.TextOut(8, 6, 'Алгоритм: ' + RadioGroupAlgorithm.Items[RadioGroupAlgorithm.ItemIndex]);
end;

procedure TForm1.PaintBox1Paint(Sender: TObject);
begin
  DrawScene(PaintBox1.Canvas, PaintBox1.Width, PaintBox1.Height);
end;

// ---------------------------------------------------------------------
// Условные обозначения под полем рисования.
// ---------------------------------------------------------------------
procedure TForm1.PaintBoxLegendPaint(Sender: TObject);
const
  KeyColor = TColor($ECECEC);    // светло-серый цвет-ключ: становится прозрачным
var
  Bmp: TBitmap;
  cnv: TCanvas;
  x, y: Integer;
begin
  // легенда рисуется на промежуточном растре с прозрачным фоном,
  // поэтому она сливается с фоном формы
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(PaintBoxLegend.Width, PaintBoxLegend.Height);
    Bmp.Transparent := True;
    Bmp.TransparentColor := KeyColor;
    cnv := Bmp.Canvas;
    cnv.Brush.Style := bsSolid;
    cnv.Brush.Color := KeyColor;
    cnv.FillRect(0, 0, Bmp.Width, Bmp.Height);
    cnv.Brush.Style := bsClear;
    cnv.Font.Style := [];
    cnv.Font.Color := RGB(0, 0, 0);
    y := Bmp.Height div 2;

    // серый пунктир - исходный отрезок
    cnv.Pen.Style := psDash;
    cnv.Pen.Width := 1;
    cnv.Pen.Color := RGB(160, 160, 160);
    x := 8;
    cnv.Line(x, y, x + 32, y);
    x := x + 40;
    cnv.TextOut(x, y - cnv.TextHeight('И') div 2, 'исходный отрезок');
    x := x + cnv.TextWidth('исходный отрезок') + 24;

    // зелёная жирная линия - видимая часть после отсечения
    cnv.Pen.Style := psSolid;
    cnv.Pen.Width := 3;
    cnv.Pen.Color := RGB(0, 170, 0);
    cnv.Line(x, y, x + 32, y);
    cnv.Pen.Width := 1;
    x := x + 40;
    cnv.TextOut(x, y - cnv.TextHeight('И') div 2, 'видимая часть после отсечения');

    PaintBoxLegend.Canvas.Draw(0, 0, Bmp);
  finally
    Bmp.Free;
  end;
end;

// ---------------------------------------------------------------------
// Первый клик задаёт начало отрезка, второй - конец (и добавляет отрезок
// в список). Каждая новая пара кликов - новый отрезок.
// ---------------------------------------------------------------------
procedure TForm1.PaintBox1MouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  n: Integer;
begin
  if Button <> mbLeft then Exit;

  if not HasFirstPoint then
  begin
    FirstX := X;
    FirstY := Y;
    HasFirstPoint := True;
  end
  else
  begin
    n := Length(Segments);
    SetLength(Segments, n + 1);
    Segments[n].X1 := FirstX;
    Segments[n].Y1 := FirstY;
    Segments[n].X2 := X;
    Segments[n].Y2 := Y;
    Segments[n].Visible := False;
    HasFirstPoint := False;
    ClippingDone := False;
  end;
  PaintBox1.Invalidate;
end;

// ---------------------------------------------------------------------
// Отсечение всех введённых отрезков алгоритмом, выбранным переключателем.
// ---------------------------------------------------------------------
procedure TForm1.ButtonClipClick(Sender: TObject);
var
  xmin, ymin, xmax, ymax: Integer;
  i: Integer;
  cx1, cy1, cx2, cy2: real;
begin
  if Length(Segments) = 0 then
  begin
    ShowMessage('Сначала задайте хотя бы один отрезок: кликните дважды на поле (начало и конец отрезка).');
    Exit;
  end;

  GetWindowRect(xmin, ymin, xmax, ymax);

  for i := 0 to High(Segments) do
  begin
    cx1 := Segments[i].X1; cy1 := Segments[i].Y1;
    cx2 := Segments[i].X2; cy2 := Segments[i].Y2;
    case RadioGroupAlgorithm.ItemIndex of
      1: Segments[i].Visible := ClipMidpoint(cx1, cy1, cx2, cy2,
           xmin, ymin, xmax, ymax);
      2: Segments[i].Visible := ClipCyrusBeck(cx1, cy1, cx2, cy2,
           xmin, ymin, xmax, ymax);
      3: Segments[i].Visible := ClipLiangBarsky(cx1, cy1, cx2, cy2,
           xmin, ymin, xmax, ymax);
    else
      // 0 - Сазерленда-Коэна
      Segments[i].Visible := ClipCohenSutherland(cx1, cy1, cx2, cy2,
        xmin, ymin, xmax, ymax);
    end;
    if Segments[i].Visible then
    begin
      Segments[i].CX1 := cx1; Segments[i].CY1 := cy1;
      Segments[i].CX2 := cx2; Segments[i].CY2 := cy2;
    end;
  end;

  ClippingDone := True;
  PaintBox1.Invalidate;
end;

// ---------------------------------------------------------------------
// При смене алгоритма сразу показываем результат уже нового алгоритма.
// ---------------------------------------------------------------------
procedure TForm1.RadioGroupAlgorithmClick(Sender: TObject);
begin
  if ClippingDone then
    ButtonClipClick(Sender);
end;

procedure TForm1.ButtonClearClick(Sender: TObject);
begin
  SetLength(Segments, 0);
  HasFirstPoint := False;
  ClippingDone := False;
  PaintBox1.Invalidate;
end;

end.

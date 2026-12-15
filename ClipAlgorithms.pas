unit ClipAlgorithms;

{$mode objfpc}{$H+}

// Алгоритмы отсечения отрезков прямоугольным окном.
// Каждый алгоритм получает отрезок (x1,y1)-(x2,y2) и окно
// [xmin..xmax] x [ymin..ymax] и возвращает True, если видимая часть
// отрезка существует. В этом случае x1,y1,x2,y2 заменяются
// координатами видимой части, иначе отрезок отбрасывается целиком.

interface

uses
  Math;

const
  INSIDE = 0;
  LEFT   = 1;
  RIGHT  = 2;
  TOP    = 4;
  BOTTOM = 8;

  MIDPOINT_EPS = 0.01;  // точность алгоритма средней точки (в пикселях)

type
  // Ребро выпуклого окна (нужно алгоритму Кируса-Бека)
  TClipEdge = record
    Nx, Ny: real;   // внешняя нормаль ребра
    Px, Py: real;   // какая-нибудь точка на ребре
  end;

function ComputeCode(x, y, xmin, ymin, xmax, ymax: real): Integer;
function ClipCohenSutherland(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
function ClipMidpoint(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
function ClipCyrusBeck(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
function ClipLiangBarsky(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;

implementation

// ---------------------------------------------------------------------
// Код Сазерленда-Коэна для точки (x,y) относительно окна [xmin..xmax]x[ymin..ymax].
// Биты: LEFT - левее окна, RIGHT - правее, TOP - выше (y меньше ymin),
// BOTTOM - ниже (y больше ymax).
// ---------------------------------------------------------------------
function ComputeCode(x, y, xmin, ymin, xmax, ymax: real): Integer;
var
  code: Integer;
begin
  code := INSIDE;
  if x < xmin then
    code := code or LEFT
  else if x > xmax then
    code := code or RIGHT;
  if y < ymin then
    code := code or TOP
  else if y > ymax then
    code := code or BOTTOM;
  Result := code;
end;

// ---------------------------------------------------------------------
// Алгоритм Сазерленда-Коэна отсечения отрезка (x1,y1)-(x2,y2) прямоугольным
// окном. Возвращает True, если видимая часть отрезка существует (и тогда
// x1,y1,x2,y2 заменяются координатами видимой части).
// ---------------------------------------------------------------------
function ClipCohenSutherland(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
var
  code1, code2, codeOut: Integer;
  x, y: real;
  accept, done: Boolean;
begin
  code1 := ComputeCode(x1, y1, xmin, ymin, xmax, ymax);
  code2 := ComputeCode(x2, y2, xmin, ymin, xmax, ymax);
  accept := False;
  done := False;
  x := 0; y := 0;

  while not done do
  begin
    if (code1 or code2) = 0 then
    begin
      // оба конца внутри окна - отрезок полностью видим
      accept := True;
      done := True;
    end
    else if (code1 and code2) <> 0 then
    begin
      // оба конца лежат вне окна с одной и той же стороны - отрезок
      // тривиально невидим целиком
      accept := False;
      done := True;
    end
    else
    begin
      // хотя бы один конец вне окна, но не тривиально невидим -
      // берём его код и находим пересечение с соответствующей стороной окна
      if code1 <> 0 then
        codeOut := code1
      else
        codeOut := code2;

      if (codeOut and TOP) <> 0 then
      begin
        x := x1 + (x2 - x1) * (ymin - y1) / (y2 - y1);
        y := ymin;
      end
      else if (codeOut and BOTTOM) <> 0 then
      begin
        x := x1 + (x2 - x1) * (ymax - y1) / (y2 - y1);
        y := ymax;
      end
      else if (codeOut and RIGHT) <> 0 then
      begin
        y := y1 + (y2 - y1) * (xmax - x1) / (x2 - x1);
        x := xmax;
      end
      else // LEFT
      begin
        y := y1 + (y2 - y1) * (xmin - x1) / (x2 - x1);
        x := xmin;
      end;

      if codeOut = code1 then
      begin
        x1 := x;
        y1 := y;
        code1 := ComputeCode(x1, y1, xmin, ymin, xmax, ymax);
      end
      else
      begin
        x2 := x;
        y2 := y;
        code2 := ComputeCode(x2, y2, xmin, ymin, xmax, ymax);
      end;
    end;
  end;
  Result := accept;
end;

// ---------------------------------------------------------------------
// Алгоритм разбиения средней точкой. Точка пересечения отрезка с границей
// окна не вычисляется - вместо этого отрезок делится пополам, пока каждый
// получившийся кусок не окажется целиком внутри окна, целиком вне окна
// или короче заданной точности MIDPOINT_EPS. Видимая часть отрезка -
// это все куски, целиком попавшие в окно.
// ---------------------------------------------------------------------
function ClipMidpoint(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
var
  resX1, resY1, resX2, resY2: real;  // найденная видимая часть
  found: Boolean;                   // найден ли хотя бы один видимый кусок

  // Рекурсивное разбиение куска (ax,ay)-(bx,by) средней точкой
  procedure Subdivide(ax, ay, bx, by: real);
  var
    c1, c2: Integer;
    mx, my: real;
  begin
    c1 := ComputeCode(ax, ay, xmin, ymin, xmax, ymax);
    c2 := ComputeCode(bx, by, xmin, ymin, xmax, ymax);
    if (c1 or c2) = 0 then
    begin
      // кусок целиком внутри окна - запоминаем его
      if not found then
      begin
        resX1 := ax;
        resY1 := ay;
        found := True;
      end;
      resX2 := bx;
      resY2 := by;
    end
    else if (c1 and c2) <> 0 then
      // кусок целиком вне окна - отбрасываем
      Exit
    else if Sqr(bx - ax) + Sqr(by - ay) <= Sqr(MIDPOINT_EPS) then
      // кусок короче заданной точности, но в окно так и не попал
      Exit
    else
    begin
      // делим кусок пополам и обрабатываем обе половины
      mx := (ax + bx) / 2;
      my := (ay + by) / 2;
      Subdivide(ax, ay, mx, my);
      Subdivide(mx, my, bx, by);
    end;
  end;

begin
  found := False;
  Subdivide(x1, y1, x2, y2);
  Result := found;
  if found then
  begin
    x1 := resX1;
    y1 := resY1;
    x2 := resX2;
    y2 := resY2;
  end;
end;

// ---------------------------------------------------------------------
// Алгоритм Кируса-Бека. Отрезок задаётся параметрически:
//   P(t) = P1 + t * (P2 - P1),  t принадлежит [0..1].
// Для каждого ребра окна находится параметр t точки пересечения с прямой
// ребра. Из всех точек входа берётся наибольший параметр tE, из всех
// точек выхода - наименьший tL. Отрезок видим, если tE <= tL, и тогда
// видимая часть - это участок P(tE)-P(tL).
// ---------------------------------------------------------------------
function ClipCyrusBeck(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
const
  N = 4;
var
  edges: array[1..N] of TClipEdge;  // четыре стороны окна
  i: Integer;
  tE, tL, t, num, den, dx, dy: real;
begin
  // стороны окна и их внешние нормали
  edges[1].Nx := -1; edges[1].Ny :=  0; edges[1].Px := xmin; edges[1].Py := ymin; // левая
  edges[2].Nx :=  1; edges[2].Ny :=  0; edges[2].Px := xmax; edges[2].Py := ymin; // правая
  edges[3].Nx :=  0; edges[3].Ny := -1; edges[3].Px := xmin; edges[3].Py := ymin; // верхняя
  edges[4].Nx :=  0; edges[4].Ny :=  1; edges[4].Px := xmin; edges[4].Py := ymax; // нижняя

  dx := x2 - x1;
  dy := y2 - y1;
  tE := 0;   // наибольший параметр точки входа
  tL := 1;   // наименьший параметр точки выхода

  for i := 1 to N do
  begin
    // P(t) лежит на прямой ребра:  n * (P(t) - Pe) = 0,
    // отсюда num + t * den = 0  и  t = num / den
    num := edges[i].Nx * (edges[i].Px - x1) + edges[i].Ny * (edges[i].Py - y1);
    den := edges[i].Nx * dx + edges[i].Ny * dy;
    if Abs(den) < 1e-12 then
    begin
      if num < 0 then
        // отрезок параллелен стороне окна и лежит вне его
        Exit(False);
    end
    else
    begin
      t := num / den;
      if den < 0 then
        tE := Max(tE, t)   // точка входа
      else
        tL := Min(tL, t);  // точка выхода
    end;
  end;

  if tE > tL then
    Exit(False);  // отрезок целиком вне окна

  x2 := x1 + dx * tL;
  y2 := y1 + dy * tL;
  x1 := x1 + dx * tE;
  y1 := y1 + dy * tE;
  Result := True;
end;

// ---------------------------------------------------------------------
// Алгоритм Лианга-Барски. Отрезок задаётся параметрически:
//   x = x1 + t * dx,  y = y1 + t * dy,  t принадлежит [0..1].
// Условия попадания точки внутрь окна записываются в виде
// неравенств  t * p <= q  для каждой из четырёх сторон. Если p < 0,
// неравенство даёт нижнюю границу t (точку входа), если p > 0 -
// верхнюю (точку выхода). Отрезок видим, если нижняя граница
// не превосходит верхнюю.
// ---------------------------------------------------------------------
function ClipLiangBarsky(var x1, y1, x2, y2: real;
  xmin, ymin, xmax, ymax: real): Boolean;
var
  dx, dy, p, q, r, t0, t1: real;
  i: Integer;
  pa, qa: array[0..3] of real;
begin
  dx := x2 - x1;
  dy := y2 - y1;

  pa[0] := -dx; qa[0] := x1 - xmin;  // левая граница:   x1 + t*dx >= xmin
  pa[1] :=  dx; qa[1] := xmax - x1;  // правая граница:  x1 + t*dx <= xmax
  pa[2] := -dy; qa[2] := y1 - ymin;  // верхняя граница: y1 + t*dy >= ymin
  pa[3] :=  dy; qa[3] := ymax - y1;  // нижняя граница:  y1 + t*dy <= ymax

  t0 := 0;  // нижняя граница параметра
  t1 := 1;  // верхняя граница параметра

  for i := 0 to 3 do
  begin
    p := pa[i];
    q := qa[i];
    if Abs(p) < 1e-12 then
    begin
      if q < 0 then
        // отрезок параллелен стороне окна и лежит вне его
        Exit(False);
    end
    else
    begin
      r := q / p;
      if p < 0 then
      begin
        if r > t0 then t0 := r;   // точка входа
      end
      else
      begin
        if r < t1 then t1 := r;   // точка выхода
      end;
    end;
  end;

  if t0 > t1 then
    Exit(False);  // отрезок целиком вне окна

  x2 := x1 + dx * t1;
  y2 := y1 + dy * t1;
  x1 := x1 + dx * t0;
  y1 := y1 + dy * t0;
  Result := True;
end;

end.

module yahoo_prices_mod
use, intrinsic :: ieee_arithmetic, only: ieee_is_nan, ieee_quiet_nan, ieee_value
implicit none

integer, parameter :: dp = kind(1.0d0)
integer, parameter :: max_symbol_len = 32
integer, parameter :: max_line_len = 1000

contains

subroutine get_yahoo_prices(tickers, ticker_file, base_dir, pyexe, pyscript, interval, period, start_date, end_date, ndays_prior)
! download yahoo price csv files for daily or intraday data
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=*), intent(in), optional :: base_dir
character(len=*), intent(in), optional :: pyexe
character(len=*), intent(in), optional :: pyscript
character(len=*), intent(in), optional :: interval
character(len=*), intent(in), optional :: period
character(len=*), intent(in), optional :: start_date
character(len=*), intent(in), optional :: end_date
integer, intent(in), optional :: ndays_prior

character(len=:), allocatable :: pyexe_
character(len=:), allocatable :: pyscript_
character(len=:), allocatable :: interval_
character(len=:), allocatable :: base_dir_
character(len=:), allocatable :: tickers_csv
character(len=:), allocatable :: cmd
integer :: ndays_prior_
integer :: cmdstat
integer :: exitstat
character(len=500) :: cmdmsg

if (.not. present(tickers) .and. .not. present(ticker_file)) then
   error stop "get_yahoo_prices: pass tickers and/or ticker_file"
end if

pyexe_ = char_or_default(pyexe, "python")
pyscript_ = char_or_default(pyscript, "get_yahoo_prices.py")
interval_ = char_or_default(interval, "5m")
base_dir_ = char_or_default(base_dir, ".")
ndays_prior_ = int_or_default(ndays_prior, 58)

if (interval_ /= "1m" .and. interval_ /= "5m" .and. interval_ /= "1d") then
   error stop "get_yahoo_prices: interval must be '1m', '5m', or '1d'"
end if

cmd = trim(pyexe_) // " " // dq(pyscript_)

if (present(ticker_file)) then
   if (len_trim(ticker_file) > 0) cmd = cmd // " --ticker-file " // dq(trim(ticker_file))
end if

if (present(tickers)) then
   tickers_csv = join_tickers(tickers)
   if (len_trim(tickers_csv) > 0) cmd = cmd // " --tickers " // dq(tickers_csv)
end if

cmd = cmd // " --base-dir " // dq(base_dir_)
cmd = cmd // " --interval " // trim(interval_)
cmd = cmd // " --ndays-prior " // int_to_str(ndays_prior_)

if (present(period)) then
   if (len_trim(period) > 0) cmd = cmd // " --period " // dq(trim(period))
end if

if (present(start_date)) then
   if (len_trim(start_date) > 0) cmd = cmd // " --start " // dq(trim(start_date))
end if

if (present(end_date)) then
   if (len_trim(end_date) > 0) cmd = cmd // " --end " // dq(trim(end_date))
end if

print *, "running: ", trim(cmd)

call execute_command_line(trim(cmd), wait=.true., exitstat=exitstat, &
   cmdstat=cmdstat, cmdmsg=cmdmsg)

if (cmdstat /= 0) then
   print *, "execute_command_line failed"
   print *, "cmdstat = ", cmdstat
   print *, "cmdmsg  = ", trim(cmdmsg)
   error stop "could not launch python"
end if

if (exitstat /= 0) then
   print *, "python returned nonzero exit status: ", exitstat
   error stop "python script failed"
end if

end subroutine get_yahoo_prices

subroutine get_yahoo_intraday(tickers, ticker_file, base_dir, pyexe, pyscript, interval, ndays_prior)
! download yahoo intraday csv files for 1m or 5m data
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=*), intent(in), optional :: base_dir
character(len=*), intent(in), optional :: pyexe
character(len=*), intent(in), optional :: pyscript
character(len=*), intent(in), optional :: interval
integer, intent(in), optional :: ndays_prior

character(len=:), allocatable :: interval_

interval_ = char_or_default(interval, "5m")
if (interval_ /= "1m" .and. interval_ /= "5m") then
   error stop "get_yahoo_intraday: interval must be '1m' or '5m'"
end if

call get_yahoo_prices( &
   tickers=tickers, &
   ticker_file=ticker_file, &
   base_dir=base_dir, &
   pyexe=pyexe, &
   pyscript=pyscript, &
   interval=interval_, &
   ndays_prior=ndays_prior)

end subroutine get_yahoo_intraday

subroutine get_yahoo_daily(tickers, ticker_file, base_dir, pyexe, pyscript, period, start_date, end_date)
! download yahoo daily csv files
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=*), intent(in), optional :: base_dir
character(len=*), intent(in), optional :: pyexe
character(len=*), intent(in), optional :: pyscript
character(len=*), intent(in), optional :: period
character(len=*), intent(in), optional :: start_date
character(len=*), intent(in), optional :: end_date

call get_yahoo_prices( &
   tickers=tickers, &
   ticker_file=ticker_file, &
   base_dir=base_dir, &
   pyexe=pyexe, &
   pyscript=pyscript, &
   interval="1d", &
   period=period, &
   start_date=start_date, &
   end_date=end_date)

end subroutine get_yahoo_daily

subroutine summarize_yahoo_prices(tickers, ticker_file, base_dir, interval, date_dir, price_column)
! summarize downloaded yahoo csv files for daily or intraday data
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=*), intent(in), optional :: base_dir
character(len=*), intent(in), optional :: interval
character(len=*), intent(in), optional :: date_dir
character(len=*), intent(in), optional :: price_column

character(len=:), allocatable :: base_dir_
character(len=:), allocatable :: interval_
character(len=:), allocatable :: date_dir_
character(len=:), allocatable :: out_dir
character(len=max_symbol_len), allocatable :: symbols(:)
character(len=32) :: dt_first
character(len=32) :: dt_last
real(kind=dp) :: px_first
real(kind=dp) :: px_last
real(kind=dp) :: ret_first_last
real(kind=dp) :: ret_min
real(kind=dp) :: ret_max
real(kind=dp) :: ret_sd
integer :: i
integer :: nobs

if (.not. present(tickers) .and. .not. present(ticker_file)) then
   error stop "summarize_yahoo_prices: pass tickers and/or ticker_file"
end if

base_dir_ = char_or_default(base_dir, ".")
interval_ = char_or_default(interval, "5m")
date_dir_ = char_or_default(date_dir, today_yyyymmdd())

if (interval_ /= "1m" .and. interval_ /= "5m" .and. interval_ /= "1d") then
   error stop "summarize_yahoo_prices: interval must be '1m', '5m', or '1d'"
end if

call collect_symbols(tickers, ticker_file, symbols)

out_dir = trim(base_dir_) // "/" // interval_dir(interval_) // "/" // trim(date_dir_)

print *
print *, "summary from directory: ", trim(out_dir)
call print_summary_header(interval_)

do i = 1, size(symbols)
   call summarize_one_csv( &
      csv_file=trim(out_dir) // "/" // trim(symbols(i)) // ".csv", &
      interval=interval_, &
      price_column=price_column, &
      nobs=nobs, &
      dt_first=dt_first, &
      dt_last=dt_last, &
      px_first=px_first, &
      px_last=px_last, &
      ret_first_last=ret_first_last, &
      ret_min=ret_min, &
      ret_max=ret_max, &
      ret_sd=ret_sd)

   call print_summary_row( &
      symbol=trim(symbols(i)), &
      interval=interval_, &
      nobs=nobs, &
      dt_first=dt_first, &
      dt_last=dt_last, &
      px_first=px_first, &
      px_last=px_last, &
      ret_first_last=ret_first_last, &
      ret_min=ret_min, &
      ret_max=ret_max, &
      ret_sd=ret_sd)
end do

end subroutine summarize_yahoo_prices

subroutine summarize_yahoo_intraday(tickers, ticker_file, base_dir, interval, date_dir, price_column)
! summarize downloaded yahoo intraday csv files
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=*), intent(in), optional :: base_dir
character(len=*), intent(in), optional :: interval
character(len=*), intent(in), optional :: date_dir
character(len=*), intent(in), optional :: price_column

character(len=:), allocatable :: interval_

interval_ = char_or_default(interval, "5m")
if (interval_ /= "1m" .and. interval_ /= "5m") then
   error stop "summarize_yahoo_intraday: interval must be '1m' or '5m'"
end if

call summarize_yahoo_prices( &
   tickers=tickers, &
   ticker_file=ticker_file, &
   base_dir=base_dir, &
   interval=interval_, &
   date_dir=date_dir, &
   price_column=price_column)

end subroutine summarize_yahoo_intraday

subroutine summarize_yahoo_daily(tickers, ticker_file, base_dir, date_dir, price_column)
! summarize downloaded yahoo daily csv files
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=*), intent(in), optional :: base_dir
character(len=*), intent(in), optional :: date_dir
character(len=*), intent(in), optional :: price_column

call summarize_yahoo_prices( &
   tickers=tickers, &
   ticker_file=ticker_file, &
   base_dir=base_dir, &
   interval="1d", &
   date_dir=date_dir, &
   price_column=price_column)

end subroutine summarize_yahoo_daily

subroutine summarize_one_csv(csv_file, interval, price_column, nobs, &
   dt_first, dt_last, px_first, px_last, ret_first_last,&
   ret_min, ret_max, ret_sd)
! read one csv file and compute summary statistics from one price column
character(len=*), intent(in) :: csv_file
character(len=*), intent(in) :: interval
character(len=*), intent(in), optional :: price_column
integer, intent(out) :: nobs
character(len=32), intent(out) :: dt_first
character(len=32), intent(out) :: dt_last
real(kind=dp), intent(out) :: px_first
real(kind=dp), intent(out) :: px_last
real(kind=dp), intent(out) :: ret_first_last
real(kind=dp), intent(out) :: ret_min
real(kind=dp), intent(out) :: ret_max
real(kind=dp), intent(out) :: ret_sd

character(len=max_line_len) :: line
character(len=max_line_len) :: header
character(len=:), allocatable :: field
character(len=:), allocatable :: dt
real(kind=dp) :: px
real(kind=dp) :: px_prev
real(kind=dp) :: ret
real(kind=dp) :: ret_sum
real(kind=dp) :: ret_sumsq
integer :: u
integer :: ios
integer :: ios2
integer :: close_col
integer :: nret

nobs = 0
nret = 0
dt_first = ""
dt_last = ""
px_first = nan_dp()
px_last = nan_dp()
ret_first_last = nan_dp()
ret_min = nan_dp()
ret_max = nan_dp()
ret_sd = nan_dp()
ret_sum = 0.0_dp
ret_sumsq = 0.0_dp

open(newunit=u, file=csv_file, status="old", action="read", iostat=ios)
if (ios /= 0) return

read(u, "(a)", iostat=ios) header
if (ios /= 0) then
   close(u)
   return
end if

close_col = choose_price_col(header, interval, price_column)
if (close_col <= 0) then
   close(u)
   error stop "summarize_one_csv: could not find price column"
end if

do
   read(u, "(a)", iostat=ios) line
   if (ios /= 0) exit
   if (len_trim(line) == 0) cycle

   dt = csv_field(line, 1)
   field = csv_field(line, close_col)
   read(field, *, iostat=ios2) px
   if (ios2 /= 0) cycle

   nobs = nobs + 1

   if (nobs == 1) then
      dt_first = display_dt(dt, interval)
      px_first = px
   else
      ret = px / px_prev - 1.0_dp
      nret = nret + 1
      ret_sum = ret_sum + ret
      ret_sumsq = ret_sumsq + ret * ret
      if (nret == 1) then
         ret_min = ret
         ret_max = ret
      else
         ret_min = min(ret_min, ret)
         ret_max = max(ret_max, ret)
      end if
   end if

   dt_last = display_dt(dt, interval)
   px_last = px
   px_prev = px
end do

close(u)

if (nobs >= 1) ret_first_last = px_last / px_first - 1.0_dp

if (nret >= 2) then
   ret_sd = sqrt(max(0.0_dp, (ret_sumsq - ret_sum * ret_sum / real(nret, dp)) / real(nret - 1, dp)))
else
   ret_sd = nan_dp()
end if

end subroutine summarize_one_csv

function choose_price_col(header, interval, price_column) result(idx)
! choose the price column index from the csv header
character(len=*), intent(in) :: header
character(len=*), intent(in) :: interval
character(len=*), intent(in), optional :: price_column
integer :: idx

idx = 0

if (present(price_column)) then
   if (len_trim(price_column) > 0) then
      idx = field_index(header, trim(price_column))
      return
   end if
end if

if (trim(interval) == "1d") then
   idx = field_index(header, "Adj Close")
   if (idx == 0) idx = field_index(header, "Close")
else
   idx = field_index(header, "Close")
end if

end function choose_price_col

subroutine collect_symbols(tickers, ticker_file, symbols)
! collect unique symbols from an array and or a ticker file
character(len=*), intent(in), optional :: tickers(:)
character(len=*), intent(in), optional :: ticker_file
character(len=max_symbol_len), allocatable, intent(out) :: symbols(:)

integer :: i
integer :: u
integer :: ios
character(len=200) :: line

if (present(ticker_file)) then
   open(newunit=u, file=trim(ticker_file), status="old", action="read", iostat=ios)
   if (ios /= 0) error stop "collect_symbols: could not open ticker_file"
   do
      read(u, "(a)", iostat=ios) line
      if (ios /= 0) exit
      call add_unique_symbol(symbols, trim(line))
   end do
   close(u)
end if

if (present(tickers)) then
   do i = 1, size(tickers)
      call add_unique_symbol(symbols, trim(tickers(i)))
   end do
end if

if (.not. allocated(symbols)) then
   error stop "collect_symbols: no symbols found"
end if

end subroutine collect_symbols

subroutine add_unique_symbol(symbols, symbol)
! append a symbol only if it is not already present
character(len=max_symbol_len), allocatable, intent(inout) :: symbols(:)
character(len=*), intent(in) :: symbol

character(len=max_symbol_len), allocatable :: tmp(:)
character(len=max_symbol_len) :: s
integer :: i
integer :: n

s = adjustl(trim(symbol))
if (len_trim(s) == 0) return

if (.not. allocated(symbols)) then
   allocate(symbols(1))
   symbols(1) = s
   return
end if

do i = 1, size(symbols)
   if (trim(symbols(i)) == trim(s)) return
end do

n = size(symbols)
allocate(tmp(n + 1))
tmp(1:n) = symbols
tmp(n + 1) = s
call move_alloc(tmp, symbols)

end subroutine add_unique_symbol

function join_tickers(tickers) result(s)
! join a ticker array into one comma separated string
character(len=*), intent(in) :: tickers(:)
character(len=:), allocatable :: s
integer :: i

s = ""
do i = 1, size(tickers)
   if (len_trim(tickers(i)) == 0) cycle
   if (len_trim(s) == 0) then
      s = trim(adjustl(tickers(i)))
   else
      s = s // "," // trim(adjustl(tickers(i)))
   end if
end do

end function join_tickers

function interval_dir(interval) result(s)
! return the output subdirectory name for an interval
character(len=*), intent(in) :: interval
character(len=:), allocatable :: s

select case (trim(interval))
case ("1m")
   s = "1_minute_prices"
case ("5m")
   s = "5_minute_prices"
case ("1d")
   s = "daily_prices"
case default
   error stop "interval_dir: bad interval"
end select

end function interval_dir

function today_yyyymmdd() result(s)
! return today's date in yyyymmdd format
character(len=:), allocatable :: s
character(len=8) :: tmp
integer :: values(8)

call date_and_time(values=values)
write(tmp, "(i4.4,2i2.2)") values(1), values(2), values(3)
s = tmp

end function today_yyyymmdd

function display_dt(s, interval) result(t)
! format a datetime string for display based on interval
character(len=*), intent(in) :: s
character(len=*), intent(in) :: interval
character(len=32) :: t
integer :: n

t = " "

if (trim(interval) == "1d") then
   n = min(10, len_trim(s))
else
   n = min(32, len_trim(s))
end if

if (n > 0) t(1:n) = s(1:n)

end function display_dt

function csv_field(line, ifield) result(s)
! return one comma separated field from a line
character(len=*), intent(in) :: line
integer, intent(in) :: ifield
character(len=:), allocatable :: s

integer :: i
integer :: i1
integer :: i2
integer :: k
integer :: n

n = len_trim(line)
i1 = 1
k = 1

do i = 1, n + 1
   if (i == n + 1 .or. line(i:i) == ",") then
      i2 = i - 1
      if (k == ifield) then
         if (i2 >= i1) then
            s = adjustl(line(i1:i2))
         else
            s = ""
         end if
         return
      end if
      k = k + 1
      i1 = i + 1
   end if
end do

s = ""

end function csv_field

function field_index(header, name) result(idx)
! return the index of a named field in a csv header line
character(len=*), intent(in) :: header
character(len=*), intent(in) :: name
integer :: idx

integer :: i
integer :: nfield
character(len=:), allocatable :: field

idx = 0
nfield = 1

do i = 1, len_trim(header)
   if (header(i:i) == ",") nfield = nfield + 1
end do

do i = 1, nfield
   field = csv_field(header, i)
   if (trim(field) == trim(name)) then
      idx = i
      return
   end if
end do

end function field_index

function char_or_default(s, default) result(t)
! return an optional character argument or a default value
character(len=*), intent(in), optional :: s
character(len=*), intent(in) :: default
character(len=:), allocatable :: t

if (present(s)) then
   t = trim(s)
else
   t = trim(default)
end if

end function char_or_default

function int_or_default(i, default) result(j)
! return an optional integer argument or a default value
integer, intent(in), optional :: i
integer, intent(in) :: default
integer :: j

if (present(i)) then
   j = i
else
   j = default
end if

end function int_or_default

function dq(s) result(t)
! surround a string with double quotes
character(len=*), intent(in) :: s
character(len=:), allocatable :: t

t = '"' // trim(s) // '"'

end function dq

function int_to_str(i) result(s)
! convert an integer to a character string
integer, intent(in) :: i
character(len=:), allocatable :: s
character(len=40) :: tmp

write(tmp, "(i0)") i
s = trim(tmp)

end function int_to_str

function nan_dp() result(x)
! return a quiet nan of kind dp
real(kind=dp) :: x

x = ieee_value(0.0_dp, ieee_quiet_nan)

end function nan_dp

function disp_f12_4(x) result(s)
! format a real value in an f12.4 field
real(kind=dp), intent(in) :: x
character(len=12) :: s

if (ieee_is_nan(x)) then
   s = "         nan"
else
   write(s, "(f12.4)") x
end if

end function disp_f12_4

function disp_f12_6(x) result(s)
! format a real value in an f12.6 field
real(kind=dp), intent(in) :: x
character(len=12) :: s

if (ieee_is_nan(x)) then
   s = "         nan"
else
   write(s, "(f12.6)") x
end if

end function disp_f12_6

function disp_char(s) result(t)
! return a printable character field or a dash if blank
character(len=*), intent(in) :: s
character(len=:), allocatable :: t

if (len_trim(s) == 0) then
   t = "-"
else
   t = trim(s)
end if

end function disp_char

subroutine print_summary_header(interval)
! print the summary table header for the chosen interval
character(len=*), intent(in) :: interval

if (trim(interval) == "1d") then
   write(*, "(1x,a12,1x,a6,1x,a10,1x,a10,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12)") &
      "symbol", "nobs", "dt_first", "dt_last", "px_first", "px_last", &
      "ret_fl", "ret_min", "ret_max", "ret_sd"
else
   write(*, "(1x,a12,1x,a6,1x,a32,1x,a32,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12)") &
      "symbol", "nobs", "dt_first", "dt_last", "px_first", "px_last", &
      "ret_fl", "ret_min", "ret_max", "ret_sd"
end if

end subroutine print_summary_header

subroutine print_summary_row(symbol, interval, nobs, dt_first, dt_last, px_first, px_last, ret_first_last, ret_min, ret_max, ret_sd)
! print one summary table row
character(len=*), intent(in) :: symbol
character(len=*), intent(in) :: interval
integer, intent(in) :: nobs
character(len=*), intent(in) :: dt_first
character(len=*), intent(in) :: dt_last
real(kind=dp), intent(in) :: px_first
real(kind=dp), intent(in) :: px_last
real(kind=dp), intent(in) :: ret_first_last
real(kind=dp), intent(in) :: ret_min
real(kind=dp), intent(in) :: ret_max
real(kind=dp), intent(in) :: ret_sd

if (trim(interval) == "1d") then
   write(*, "(1x,a12,1x,i6,1x,a10,1x,a10,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12)") &
      trim(symbol), nobs, &
      disp_char(dt_first), disp_char(dt_last), &
      disp_f12_4(px_first), &
      disp_f12_4(px_last), &
      disp_f12_6(ret_first_last), &
      disp_f12_6(ret_min), &
      disp_f12_6(ret_max), &
      disp_f12_6(ret_sd)
else
   write(*, "(1x,a12,1x,i6,1x,a32,1x,a32,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12,1x,a12)") &
      trim(symbol), nobs, &
      disp_char(dt_first), disp_char(dt_last), &
      disp_f12_4(px_first), &
      disp_f12_4(px_last), &
      disp_f12_6(ret_first_last), &
      disp_f12_6(ret_min), &
      disp_f12_6(ret_max), &
      disp_f12_6(ret_sd)
end if

end subroutine print_summary_row

end module yahoo_prices_mod

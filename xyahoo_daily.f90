program xyahoo_daily
use yahoo_prices_mod, only: get_yahoo_daily, summarize_yahoo_daily
implicit none

logical, parameter :: run_download = .true.
logical, parameter :: run_summary = .true.

character(len=8), parameter :: tickers(2) = [character(len=8) :: "SPY", "XLF"]

call check_tickers_all_caps(tickers)

print *, "testing yahoo_prices_mod daily"

if (run_download) then
   call get_yahoo_daily( &
      tickers=tickers, &
      ticker_file="etf_symbols.txt", &
      base_dir="stocks_daily_test", &
      start_date="2020-01-01")     
end if

if (run_summary) then
   call summarize_yahoo_daily( &
      tickers=tickers, &
      ticker_file="etf_symbols.txt", &
      base_dir="stocks_daily_test")
end if

print *
print *, "done"

contains

subroutine check_tickers_all_caps(tickers)
character(len=*), intent(in) :: tickers(:)
integer :: i

do i = 1, size(tickers)
   if (scan(trim(tickers(i)), "abcdefghijklmnopqrstuvwxyz") > 0) then
      print *, "ticker is not all caps: ", trim(tickers(i))
      error stop "tickers must be uppercase"
   end if
end do

end subroutine check_tickers_all_caps

end program xyahoo_daily

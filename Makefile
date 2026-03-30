fc = gfortran
fflags = -std=f2018 -Wall -Wextra -Wimplicit-interface -Wcharacter-truncation -Wunderflow -Wno-unused-dummy-argument -pedantic-errors -fcheck=all -fbacktrace

mod_src = yahoo_prices.f90
intraday_src = xyahoo_intraday.f90
daily_src = xyahoo_daily.f90

intraday_exe = yahoo_intraday.exe
daily_exe = yahoo_daily.exe

rm_cmd = rm -f

.PHONY: all intraday daily run_intraday run_daily clean

all: $(intraday_exe) $(daily_exe)

intraday: $(intraday_exe)

daily: $(daily_exe)

$(intraday_exe): $(mod_src) $(intraday_src)
	$(fc) $(fflags) -o $@ $^

$(daily_exe): $(mod_src) $(daily_src)
	$(fc) $(fflags) -o $@ $^

run_intraday: $(intraday_exe)
	./$(intraday_exe)

run_daily: $(daily_exe)
	./$(daily_exe)

clean:
	$(rm_cmd) *.exe *.o *.obj *.mod

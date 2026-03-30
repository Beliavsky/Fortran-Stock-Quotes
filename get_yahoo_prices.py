"""get historical stock data from yahoo finance"""

import argparse
import os
import time
from datetime import date, timedelta

import yfinance as yf


def add_unique(symbols, seen, symbol):
    symbol = symbol.strip()
    if not symbol:
        return
    if symbol not in seen:
        symbols.append(symbol)
        seen.add(symbol)


def get_symbols(ticker_file=None, tickers_arg=None):
    symbols = []
    seen = set()

    if ticker_file is not None:
        with open(ticker_file, "r") as f:
            for line in f:
                add_unique(symbols, seen, line)

    if tickers_arg is not None:
        for symbol in tickers_arg.split(","):
            add_unique(symbols, seen, symbol)

    return symbols


def interval_dir(interval):
    if interval == "1m":
        return os.path.join("1_minute_prices")
    if interval == "5m":
        return os.path.join("5_minute_prices")
    if interval == "1d":
        return os.path.join("daily_prices")
    raise ValueError(f"unsupported interval: {interval}")


def default_download_args(interval, ndays_prior):
    if interval == "1m":
        period = "5d"
        start = None
        end = None
    elif interval == "5m":
        period = None
        start = (date.today() - timedelta(days=ndays_prior)).strftime("%Y-%m-%d")
        end = None
    elif interval == "1d":
        period = "max"
        start = None
        end = None
    else:
        raise ValueError(f"unsupported interval: {interval}")
    return period, start, end


def main():
    t0 = time.time()

    parser = argparse.ArgumentParser()
    parser.add_argument("--ticker-file")
    parser.add_argument("--tickers")
    parser.add_argument("--interval", choices=["1m", "5m", "1d"], default="5m")
    parser.add_argument("--period")
    parser.add_argument("--start")
    parser.add_argument("--end")
    parser.add_argument("--ndays-prior", type=int, default=58)
    parser.add_argument("--base-dir", default=".")
    args = parser.parse_args()

    if args.ticker_file is None and args.tickers is None:
        raise SystemExit("pass --ticker-file and/or --tickers")

    today_str = date.today().strftime("%Y%m%d")
    print(today_str)
    print("program:", os.path.basename(__file__))

    period_default, start_default, end_default = default_download_args(
        args.interval, args.ndays_prior
    )

    period = args.period if args.period else period_default
    start = args.start if args.start else start_default
    end = args.end if args.end else end_default

    out_dir = os.path.join(args.base_dir, interval_dir(args.interval), today_str)
    os.makedirs(out_dir, exist_ok=True)

    print("ticker_file:", args.ticker_file)
    print("tickers:", args.tickers)
    print("interval:", args.interval)
    print("period:", period)
    print("start:", start)
    print("end:", end)

    symbols = get_symbols(args.ticker_file, args.tickers)
    dict_num_obs = {}

    for symbol in symbols:
        xx = yf.Ticker(symbol)
        kwargs = {"interval": args.interval}
        if start is not None or end is not None:
            if start is not None:
                kwargs["start"] = start
            if end is not None:
                kwargs["end"] = end
        elif period is not None:
            kwargs["period"] = period

        df_prices = xx.history(**kwargs)
        nobs = df_prices.shape[0]
        dict_num_obs[symbol] = nobs

        print("\nsymbol, #obs =", symbol, nobs)
        if nobs > 0:
            print(df_prices.iloc[[0, -1], :].to_string())
            df_prices.to_csv(os.path.join(out_dir, symbol + ".csv"))

    print("\n%12s" % "symbol", "%8s" % "#obs")
    for symbol, nobs in dict_num_obs.items():
        print("%12s" % symbol, "%8d" % nobs)

    print("\n#symbols:", len(dict_num_obs))
    print("wrote to", out_dir)
    print("time elapsed (s):", "%0.2f" % (time.time() - t0))


if __name__ == "__main__":
    main()
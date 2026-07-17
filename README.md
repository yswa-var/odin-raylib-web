PATH="/opt/homebrew/bin:$PATH" ./build_web.sh && (cd build/web && python3 -m http.server 8080)

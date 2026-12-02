# F1-final

## Telemetry backend

The iOS app uses the FastF1 HTTP service in `backend/main.py` for session schedules, participants, and historical lap comparisons. Run it locally with:

```sh
cd backend
python3 -m pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000
```

The app's development URL defaults to `http://127.0.0.1:8000`. For a physical device or deployed build, configure the `FastF1APIBaseURL` Info.plist key to the backend's HTTPS URL; do not put credentials in the app.

FastF1 full telemetry and its track-position/corner data require the backend to load complete FastF1 session data. Configure any required `F1_USERNAME` and `F1_PASSWORD` credentials only in the backend's secret environment. If complete track data is unavailable, the app may still show returned speed traces, but it reports that circuit animation and verified distance-based analysis are unavailable rather than generating a substitute track.

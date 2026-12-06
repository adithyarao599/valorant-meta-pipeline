# Runs the whole SQL pipeline inside the Docker database, in order, and stops at the first error.
# Run from the project folder (PowerShell):   .\scripts\run_pipeline.ps1
# Needs: Docker Desktop running, and a .env file (copy .env.example).
#
# Default: the data is loaded by sql/2_load_data_docker.sql (psql \copy).
# With -PythonLoader: it is loaded by scripts/load_data.py instead (needs the Python setup in PROJECT_GUIDE section 17):
#   .\scripts\run_pipeline.ps1 -PythonLoader
#
# After the SQL files it runs dbt (dbt run + dbt test in valorant_dbt/), which builds the dbt_star schema and checks it.
# Skip that part with:   .\scripts\run_pipeline.ps1 -SkipDbt
param([switch]$PythonLoader, [switch]$SkipDbt)

$ErrorActionPreference = "Stop"
Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#=\s]+)\s*=\s*(.*)$') { Set-Variable -Name $matches[1] -Value $matches[2] }
}

Write-Host "Starting the database container..."
docker compose up -d
if ($LASTEXITCODE -ne 0) { throw "docker compose up failed" }

Write-Host "Waiting until Postgres is ready..."
for ($i = 0; $i -lt 30; $i++) {
    docker compose exec -T db pg_isready -U $POSTGRES_USER -d $POSTGRES_DB *> $null
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 2
}
if ($LASTEXITCODE -ne 0) { throw "Postgres did not become ready" }

$files = @("1_create_tables.sql", "2_load_data_docker.sql", "3_check_data.sql", "4_clean_data.sql", "6_tables_for_powerbi.sql", "7_star_schema.sql")
foreach ($f in $files) {
    Write-Host "`n=== Running $f ===" -ForegroundColor Cyan
    if ($PythonLoader -and $f -eq "2_load_data_docker.sql") {
        $py = if (Test-Path ".venv\Scripts\python.exe") { ".venv\Scripts\python.exe" } else { "python" }
        & $py scripts/load_data.py
        if ($LASTEXITCODE -ne 0) { throw "load_data.py failed" }
        continue
    }
    docker compose exec -T db psql -U $POSTGRES_USER -d $POSTGRES_DB -v ON_ERROR_STOP=1 -f "/sql/$f"
    if ($LASTEXITCODE -ne 0) { throw "$f failed" }
}
if (-not $SkipDbt) {
    $dbt = Join-Path (Get-Location) ".venv\Scripts\dbt.exe"
    if (-not (Test-Path $dbt)) { $dbt = "dbt" }
    Push-Location valorant_dbt
    try {
        Write-Host "`n=== dbt run ===" -ForegroundColor Cyan
        & $dbt run
        if ($LASTEXITCODE -ne 0) { throw "dbt run failed" }
        Write-Host "`n=== dbt test ===" -ForegroundColor Cyan
        & $dbt test
        if ($LASTEXITCODE -ne 0) { throw "dbt test failed" }
    } finally { Pop-Location }
}

Write-Host "`nDone. Connect from pgAdmin / Power BI at localhost:$POSTGRES_PORT, database $POSTGRES_DB (schemas: star = hand-built SQL, dbt_star = built by dbt)." -ForegroundColor Green

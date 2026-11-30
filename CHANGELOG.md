# Changelog

All notable changes to TeslaMate Tire Management will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2025-11-30

### Added
- **Physical tire sets + usage periods** architecture:
  - `physical_tire_sets` - the tires you actually own
  - `tire_periods` - when each physical set was mounted
  - `physical_set_statistics` - lifetime statistics per physical set
- Migration script `migration_to_physical_sets.sql` (legacy `tire_sets` → v2)
- Helper functions `add_new_tire_set()` and `remount_tire_set()`
- Views `physical_sets_with_stats` and `tire_periods_with_stats`
- 15-panel Grafana dashboard: physical sets, current period, TPMS pressure,
  season/pressure alerts, consumption history, per-set comparison
- Multi-vehicle dashboard variable (`$car_id`)
- Efficiency based on the car's typical consumption (`cars.efficiency`),
  with a reference line at 189 Wh/km (19 kWh/100 km for the Model S 75D)
- Conditional colors on the “Efficacité %” columns (green ≥ 100 %, yellow 90–100 %,
  red < 90 %)

### Changed
- `update_tire_statistics()` replaces `update_current_tire_stats()`.
  It recalculates **all** periods (including closed ones) and uses an exclusive
  `date_end` (`d.start_date < tp.date_end`).
- Efficiency formula is now consumption-based:
  `cars.efficiency × 1000 ÷ consumption_Wh/km × 100`.
  The old rated-range efficiency (61–87 %) and the theoretical 187.5 Wh/km
  reference are no longer used.
- Dashboard title is now “Gestion des Pneus V2”.
- Consumption stays calibrated with the 162 Wh/km factor, trips < 5 km excluded.

### Fixed
- Pressure alert no longer shows a false “OK” when no TPMS data is available.
- Season alert labels now match the actual mounted tire type.
- `wH/km` typo corrected to `Wh/km` in the dashboard and scripts.
- Active-period queries are filtered by vehicle and ordered by start date.
- TPMS history is aggregated hourly instead of returning ~28k raw points.

### Migration
- Existing v1 installations: run `migration_to_physical_sets.sql`.
- Fresh installations: run `tire_management.sql` then
  `migration_to_physical_sets.sql`.
- Legacy tables are kept as `tire_sets_backup_pre_migration` and
  `tire_set_statistics_backup_pre_migration`.

## [1.0.0] - 2025-11-20

### Added
- Initial release of TeslaMate Tire Management System
- Database schema with `tire_models`, `tire_sets`, and `tire_set_statistics` tables
- `tire_sets_with_stats` view for easy querying
- `update_current_tire_stats()` function for automatic statistics calculation
- Calibrated conversion factor (162) for Tesla Model S 75D
- Distance filter (>= 5 km) to exclude short trip outliers
- Driving efficiency calculation based on rated range
- Temperature correlation tracking
- Grafana dashboard with 7+ panels:
  - Overview table with all tire sets
  - Distance and consumption charts
  - Current tire gauges
  - Summer vs Winter comparison
  - Temperature correlation
- Automated update script (`update_current_tire.sh`)
- Example data file with sample tire history
- Comprehensive documentation (README, QUICKSTART, INSTALLATION)
- MIT License

### Technical Details
- **Conversion Factor:** 162 Wh/km (calibrated against TeslaFi historical data)
- **Distance Filter:** >= 5 km (excludes outlier short trips)
- **Efficiency Formula:** `(distance / rated_range_used) × 100`
- **Weighted Average:** Uses `SUM() / SUM()` not `AVG()` for accurate consumption

### Documentation
- English and French bilingual README
- Quick Start guide (5-minute setup)
- Detailed installation instructions
- Troubleshooting guide
- Database schema documentation
- Example queries and use cases

## [Unreleased]

### Planned Features
- Automatic statistics refresh via PostgreSQL triggers
- Tire wear prediction
- Cost per kilometer tracking (uses `purchase_price`)
- Rotation reminder alerts
- Mobile app integration via API
- Advanced analytics dashboard
- Multi-vehicle dashboards refinements

### Under Consideration
- Tire tread depth tracking
- Service history integration
- Weather API integration for better temperature correlation
- Export to CSV/PDF reports
- Email notifications for anomalies
- Integration with tire vendor APIs

## Version History

### v2.0.0 (2025-11-30) - Physical Tire Sets

Migration to physical tire sets and usage periods, new 15-panel dashboard,
consumption-based efficiency (189 Wh/km reference), TPMS and alert panels.

### v1.0.0 (2025-11-20) - Initial Release

The first public release includes all core functionality:
- Complete tire tracking system
- Automatic statistics from TeslaMate data
- Grafana visualization
- Calibrated for accurate consumption tracking
- Full documentation

---

## Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## Reporting Issues

Found a bug or have a feature request? Please [open an issue](https://github.com/jackseg80/teslamate-tire-management/issues) on GitHub.

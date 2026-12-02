from my_project.solar.dao.maintenance import LOG_TABLES, MaintenanceVisitDao, StoredProgramDao
from my_project.solar.dao import StationDao
from my_project.solar.service.base import BaseService
from my_project.utils.errors import NotFoundError, ValidationError


class MaintenanceVisitService(BaseService):
    dao_class = MaintenanceVisitDao
    label = "Візит"

    def __init__(self):
        super().__init__()
        self.station_dao = StationDao()

    def visits_of_station(self, station_id):
        station = self.station_dao.find_by_id(station_id)
        if station is None:
            raise NotFoundError(f"Станцію з id={station_id} не знайдено")
        return station, self.dao.find_by_station(station_id)


def _required(data, names):
    if not isinstance(data, dict):
        raise ValidationError("Тіло запиту має бути JSON-об'єктом")
    missing = [n for n in names if data.get(n) in (None, "")]
    if missing:
        raise ValidationError(f"Відсутні обов'язкові поля: {', '.join(missing)}")


def _text(data, name):
    value = data.get(name)
    if value is not None and not isinstance(value, str):
        raise ValidationError(f"Поле '{name}' має бути рядком")
    return value.strip() if value else None


class StoredProgramService:
    ALLOWED_FUNCS = ("MAX", "MIN", "SUM", "AVG")

    def __init__(self):
        self.dao = StoredProgramDao()

    def add_owner(self, data):
        _required(data, ("first_name", "last_name", "phone"))
        args = [_text(data, n) for n in ("first_name", "last_name", "phone", "email", "passport_no")]
        return self.dao.call("sp_add_owner", args)[0]

    def link_owner_to_station(self, data):
        _required(data, ("first_name", "last_name", "station_name", "since_date"))
        share = data.get("ownership_share", 100)
        if isinstance(share, bool) or not isinstance(share, (int, float)):
            raise ValidationError("Поле 'ownership_share' має бути числом")
        args = [_text(data, "first_name"), _text(data, "last_name"), _text(data, "station_name"),
                share, _text(data, "since_date")]
        return self.dao.call("sp_link_owner_to_station", args)[0]

    def noname_batch(self):
        return self.dao.call("sp_insert_noname_batch")

    def power_stat(self, func):
        func = (func or "").upper()
        if func not in self.ALLOWED_FUNCS:
            raise ValidationError("Параметр 'func' має бути одним зі значень: " + ", ".join(self.ALLOWED_FUNCS))
        return self.dao.call("sp_panel_power_stat", [func])[0]

    def power_stats(self):
        return self.dao.call("sp_panel_power_stats")[0]

    def split_owners(self):
        return self.dao.call("sp_split_owners_random")

    def log(self, kind):
        if kind not in LOG_TABLES:
            raise NotFoundError("Невідомий журнал")
        return self.dao.read_log(kind)

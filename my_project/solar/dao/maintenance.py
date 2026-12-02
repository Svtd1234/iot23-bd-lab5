from my_project.solar.dao.base import BaseDao, translate_db_errors
from my_project.solar.domain.maintenance import MaintenanceVisit

LOG_TABLES = {
    "owners-deleted": ("owners_delete_log", "log_id"),
    "stations-updated": ("stations_update_log", "log_id"),
}


class MaintenanceVisitDao(BaseDao):
    entity = MaintenanceVisit

    def find_by_station(self, station_id):
        return self.find_by("station_id", station_id, order_by="visit_date, visit_id")


class StoredProgramDao:

    @property
    def db(self):
        from my_project.utils.db import get_db
        return get_db()

    @translate_db_errors
    def call(self, name, args=()):
        return self.db.call(name, args)

    def read_log(self, kind):
        table, order = LOG_TABLES[kind]
        return self.db.fetch_all(f"SELECT * FROM {table} ORDER BY {order}")

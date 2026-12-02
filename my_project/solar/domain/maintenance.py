from my_project.solar.domain.base import Entity


class MaintenanceVisit(Entity):
    TABLE = "maintenance_visits"
    PK = {"visit_id": "int"}
    FIELDS = {
        "station_id": "int",
        "visit_date": "date",
        "technician": "str",
        "work_order": "str",
        "description": "str",
    }
    REQUIRED = ("station_id", "visit_date", "technician", "work_order")

from my_project.solar.controller.maintenance import MaintenanceVisitController, StoredProgramController
from my_project.solar.route.base import register_crud, register_view

visit_controller = MaintenanceVisitController()
stored_controller = StoredProgramController()


def register_maintenance_routes(bp):
    register_crud(bp, "/maintenance-visits", "maintenance_visit", visit_controller, ("visit_id",))
    register_view(bp, "/stations/<int:station_id>/visits", "station_visits", visit_controller.visits_of_station)

    bp.add_url_rule("/procedures/add-owner", "proc_add_owner", stored_controller.add_owner, methods=["POST"])
    bp.add_url_rule("/procedures/link-owner-station", "proc_link_owner_station",
                    stored_controller.link_owner_to_station, methods=["POST"])
    bp.add_url_rule("/procedures/noname-batch", "proc_noname_batch", stored_controller.noname_batch, methods=["POST"])
    bp.add_url_rule("/procedures/panel-power-stat", "proc_power_stat", stored_controller.power_stat, methods=["GET"])
    bp.add_url_rule("/procedures/panel-power-stats", "proc_power_stats", stored_controller.power_stats, methods=["GET"])
    bp.add_url_rule("/procedures/split-owners", "proc_split_owners", stored_controller.split_owners, methods=["POST"])
    register_view(bp, "/logs/<kind>", "trigger_logs", stored_controller.log)

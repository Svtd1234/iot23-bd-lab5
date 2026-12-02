from flask import jsonify, request

from my_project.solar.controller.base import BaseController, children_response, json_body, row_dto
from my_project.solar.service.maintenance import MaintenanceVisitService, StoredProgramService


def _dto(row):
    return row_dto(row)


class MaintenanceVisitController(BaseController):
    def __init__(self):
        super().__init__(MaintenanceVisitService())

    def visits_of_station(self, station_id):
        parent, children = self.service.visits_of_station(station_id)
        return children_response("station", parent, "visits", children)


class StoredProgramController:

    def __init__(self):
        self.service = StoredProgramService()

    def add_owner(self):
        return jsonify(_dto(self.service.add_owner(json_body()))), 201

    def link_owner_to_station(self):
        return jsonify(_dto(self.service.link_owner_to_station(json_body()))), 201

    def noname_batch(self):
        rows = self.service.noname_batch()
        return jsonify({"inserted": len(rows), "rows": [_dto(r) for r in rows]}), 201

    def power_stat(self):
        return jsonify(_dto(self.service.power_stat(request.args.get("func")))), 200

    def power_stats(self):
        return jsonify(_dto(self.service.power_stats())), 200

    def split_owners(self):
        rows = self.service.split_owners()
        return jsonify({"tables": [_dto(r) for r in rows]}), 201

    def log(self, kind):
        return jsonify([_dto(r) for r in self.service.log(kind)]), 200

"""Complete the leader's verified dev-to-main delivery using the school API."""
import json
import os
import re
import sys
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import build_opener, HTTPRedirectHandler, Request

PROJECT = 2756
API = f"https://mirrors.sustech.edu.cn/git/api/v4/projects/{PROJECT}"
MRS = "/merge_requests"


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request(method, path, data=None):
    body = None if data is None else json.dumps(data).encode()
    headers = {"PRIVATE-TOKEN": os.environ["CS207_GITLAB_TOKEN"], "Content-Type": "application/json"}
    req = Request(API + path, data=body, headers=headers, method=method)
    with build_opener(NoRedirect()).open(req, timeout=30) as response:
        return json.load(response)


def open_request():
    filters = urlencode(dict(scope="all", state="opened", source_branch="dev", target_branch="main"))
    matches = [mr for mr in request("GET", MRS + "?" + filters)
               if mr["source_project_id"] == PROJECT and mr["target_project_id"] == PROJECT]
    if matches:
        return matches[0]
    return None


def merge(head):
    project = request("GET", "")
    if project["path_with_namespace"].lower() != "cs207fall26/tue78_02/project" or project.get("squash_option") == "always":
        sys.exit("学校项目路径不匹配，或项目要求 squash；请在学校页面核对。")
    mr = open_request()
    if not mr:
        try:
            mr = request("POST", MRS, dict(source_branch="dev", target_branch="main",
                                          title="提交 EGO1 数字华容道项目", squash=False,
                                          remove_source_branch=False))
        except HTTPError as error:
            mr = open_request()
            if not mr:
                raise error
    path = f"{MRS}/{mr['iid']}"
    print("学校合并请求", mr["web_url"], flush=True)
    previous = None
    while True:
        mr = request("GET", path)
        if (mr["source_branch"], mr["target_branch"], mr["source_project_id"], mr["target_project_id"]) != ("dev", "main", PROJECT, PROJECT):
            sys.exit("合并请求的分支或项目已更改，请重新核对。")
        if mr["state"] == "merged":
            return
        if mr["state"] != "opened" or mr.get("sha") != head:
            sys.exit("合并请求已关闭或 dev 终点已变化，请重新核对。")
        status = mr.get("detailed_merge_status")
        if status != previous:
            print("GitLab 合并状态", status, flush=True)
            previous = status
        if (mr.get("head_pipeline") or {}).get("status") in {"failed", "canceled"}:
            sys.exit("流水线失败或取消，请在合并请求处理后重试。")
        if status == "mergeable":
            result = request("PUT", path + "/merge", dict(sha=head, squash=False, should_remove_source_branch=False))
            if result["state"] == "merged":
                return
        elif status not in {"checking", "unchecked", "preparing", "approvals_syncing", "ci_still_running",
                            "ci_must_pass", "not_approved", "discussions_not_resolved", "status_checks_must_pass",
                            "merge_time", "merge_request_blocked"}:
            sys.exit("请先在上述合并请求处理 GitLab 显示的阻塞，然后重跑组长命令。")
        time.sleep(15)


if __name__ == "__main__":
    if len(sys.argv) != 2 or not re.fullmatch("[0-9a-f]{40}", sys.argv[1]) or not os.environ.get("CS207_GITLAB_TOKEN"):
        sys.exit("请通过 push-school-batch.sh --auto 1 --merge 启动。")
    try:
        merge(sys.argv[1])
    except (OSError, ValueError) as error:
        sys.exit(f"学校 GitLab API 请求失败：{error}。请核对网络、api 令牌和 main 合并权限后重试。")

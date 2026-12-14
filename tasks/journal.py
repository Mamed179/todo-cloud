"""Журнал действий в YDB Serverless.

Подключается переменными окружения YDB_ENDPOINT и YDB_DATABASE.
На ВМ вход в YDB идёт через сервисный аккаунт ВМ (токен берётся из
сервиса метаданных), поэтому никаких ключей в приложении нет.
Если переменные не заданы или YDB недоступна, приложение продолжает работать:
сбой журнала не должен ломать основную функцию.
"""
import logging
import os
import threading
import time
import uuid
from datetime import datetime, timezone

import ydb

log = logging.getLogger(__name__)

TABLE = "task_journal"
_lock = threading.Lock()
_pool = None


def enabled():
    return bool(os.getenv("YDB_ENDPOINT") and os.getenv("YDB_DATABASE"))


def _endpoint():
    endpoint = os.environ["YDB_ENDPOINT"]
    return endpoint if "://" in endpoint else "grpcs://" + endpoint


def _ensure_table(session, path):
    try:
        session.describe_table(path)
    except ydb.SchemeError:
        description = (
            ydb.TableDescription()
            .with_column(ydb.Column("id", ydb.OptionalType(ydb.PrimitiveType.Utf8)))
            .with_column(ydb.Column("created_at", ydb.OptionalType(ydb.PrimitiveType.Timestamp)))
            .with_column(ydb.Column("action", ydb.OptionalType(ydb.PrimitiveType.Utf8)))
            .with_column(ydb.Column("task_id", ydb.OptionalType(ydb.PrimitiveType.Int64)))
            .with_column(ydb.Column("title", ydb.OptionalType(ydb.PrimitiveType.Utf8)))
            .with_primary_key("id")
        )
        session.create_table(path, description)


def _get_pool():
    global _pool
    with _lock:
        if _pool is None:
            database = os.environ["YDB_DATABASE"]
            driver = ydb.Driver(
                endpoint=_endpoint(),
                database=database,
                credentials=ydb.iam.MetadataUrlCredentials(),
            )
            driver.wait(timeout=10, fail_fast=True)
            pool = ydb.SessionPool(driver)
            pool.retry_operation_sync(lambda s: _ensure_table(s, f"{database}/{TABLE}"))
            _pool = pool
    return _pool


_INSERT = f"""
DECLARE $id AS Utf8;
DECLARE $created_at AS Timestamp;
DECLARE $action AS Utf8;
DECLARE $task_id AS Int64;
DECLARE $title AS Utf8;
UPSERT INTO {TABLE} (id, created_at, action, task_id, title)
VALUES ($id, $created_at, $action, $task_id, $title);
"""


def record(action, task_id, title):
    """Записать событие. Никогда не бросает исключений наружу."""
    if not enabled():
        return
    try:
        params = {
            "$id": str(uuid.uuid4()),
            "$created_at": int(time.time() * 1_000_000),
            "$action": action,
            "$task_id": int(task_id),
            "$title": title,
        }

        def write(session):
            prepared = session.prepare(_INSERT)
            session.transaction(ydb.SerializableReadWrite()).execute(
                prepared, params, commit_tx=True
            )

        _get_pool().retry_operation_sync(write)
    except Exception:
        log.exception("Не удалось записать событие в журнал YDB")


def _to_datetime(value):
    if isinstance(value, datetime):
        return value
    return datetime.fromtimestamp(int(value) / 1_000_000, tz=timezone.utc)


def read(limit=50):
    """Вернуть (записи, ошибка). Записи: список словарей, новые сверху."""
    if not enabled():
        return [], "Журнал YDB не подключён: не заданы YDB_ENDPOINT и YDB_DATABASE."
    try:
        query = (
            f"SELECT id, created_at, action, task_id, title FROM {TABLE} "
            f"ORDER BY created_at DESC LIMIT {int(limit)};"
        )

        def select(session):
            return session.transaction(ydb.OnlineReadOnly()).execute(query, commit_tx=True)

        result = _get_pool().retry_operation_sync(select)
        rows = [
            {
                "created_at": _to_datetime(row["created_at"]),
                "action": row["action"],
                "task_id": row["task_id"],
                "title": row["title"],
            }
            for row in result[0].rows
        ]
        return rows, None
    except Exception:
        log.exception("Не удалось прочитать журнал YDB")
        return [], "Не удалось прочитать журнал из YDB. Подробности в логах приложения."

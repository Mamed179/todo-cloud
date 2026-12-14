from django.test import TestCase
from django.urls import reverse

from .models import Task


class CrudTests(TestCase):
    def test_full_cycle(self):
        """Сценарий из критерия проверки: создать, прочитать, изменить, удалить."""
        response = self.client.post(reverse("task-create"), {"title": "Сдать проект"})
        self.assertRedirects(response, reverse("task-list"))
        task = Task.objects.get()

        self.assertContains(self.client.get(reverse("task-list")), "Сдать проект")
        self.assertContains(self.client.get(reverse("task-detail", args=[task.pk])), "Сдать проект")

        self.client.post(reverse("task-update", args=[task.pk]), {"title": "Проект сдан", "is_done": "on"})
        task.refresh_from_db()
        self.assertEqual(task.title, "Проект сдан")
        self.assertTrue(task.is_done)

        self.client.post(reverse("task-delete", args=[task.pk]))
        self.assertFalse(Task.objects.exists())
        self.assertNotContains(self.client.get(reverse("task-list")), "Проект сдан")

    def test_empty_title_rejected(self):
        response = self.client.post(reverse("task-create"), {"title": ""})
        self.assertEqual(response.status_code, 200)
        self.assertFalse(Task.objects.exists())

    def test_health(self):
        self.assertEqual(self.client.get("/health").json(), {"status": "ok"})


class JournalTests(TestCase):
    def test_crud_writes_journal(self):
        from unittest import mock

        with mock.patch("tasks.views.journal.record") as record:
            self.client.post(reverse("task-create"), {"title": "A"})
            task = Task.objects.get()
            self.client.post(reverse("task-update", args=[task.pk]), {"title": "B"})
            pk = task.pk
            self.client.post(reverse("task-delete", args=[task.pk]))
        self.assertEqual(
            [c.args for c in record.call_args_list],
            [("create", pk, "A"), ("update", pk, "B"), ("delete", pk, "B")],
        )

    def test_history_without_ydb_shows_notice(self):
        response = self.client.get(reverse("history"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "не подключён")

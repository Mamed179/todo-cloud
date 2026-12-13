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

from django.db import models


class Task(models.Model):
    title = models.CharField("Название", max_length=200)
    description = models.TextField("Описание", blank=True)
    due_date = models.DateField("Срок", null=True, blank=True)
    is_done = models.BooleanField("Выполнена", default=False)
    created_at = models.DateTimeField("Создана", auto_now_add=True)

    class Meta:
        ordering = ["is_done", "-created_at"]

    def __str__(self):
        return self.title

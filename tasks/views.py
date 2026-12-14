from django.contrib import messages
from django.contrib.messages.views import SuccessMessageMixin
from django.urls import reverse_lazy
from django.views.generic import CreateView, DeleteView, DetailView, ListView, TemplateView, UpdateView

from . import journal
from .forms import TaskForm
from .models import Task


class TaskList(ListView):  # Read: список
    model = Task


class TaskDetail(DetailView):  # Read: одна запись
    model = Task


class TaskCreate(SuccessMessageMixin, CreateView):  # Create
    model = Task
    form_class = TaskForm
    success_url = reverse_lazy("task-list")
    success_message = "Задача создана"

    def form_valid(self, form):
        response = super().form_valid(form)
        journal.record("create", self.object.pk, self.object.title)
        return response


class TaskUpdate(SuccessMessageMixin, UpdateView):  # Update
    model = Task
    form_class = TaskForm
    success_url = reverse_lazy("task-list")
    success_message = "Задача изменена"

    def form_valid(self, form):
        response = super().form_valid(form)
        journal.record("update", self.object.pk, self.object.title)
        return response


class TaskDelete(DeleteView):  # Delete
    model = Task
    success_url = reverse_lazy("task-list")

    def form_valid(self, form):
        task_id, title = self.object.pk, self.object.title
        response = super().form_valid(form)
        messages.success(self.request, "Задача удалена")
        journal.record("delete", task_id, title)
        return response


class History(TemplateView):  # Журнал действий из YDB
    template_name = "tasks/history.html"

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        context["entries"], context["error"] = journal.read()
        return context

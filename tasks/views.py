from django.contrib import messages
from django.contrib.messages.views import SuccessMessageMixin
from django.urls import reverse_lazy
from django.views.generic import CreateView, DeleteView, DetailView, ListView, UpdateView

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


class TaskUpdate(SuccessMessageMixin, UpdateView):  # Update
    model = Task
    form_class = TaskForm
    success_url = reverse_lazy("task-list")
    success_message = "Задача изменена"


class TaskDelete(DeleteView):  # Delete
    model = Task
    success_url = reverse_lazy("task-list")

    def form_valid(self, form):
        messages.success(self.request, "Задача удалена")
        return super().form_valid(form)

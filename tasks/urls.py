from django.urls import path

from . import views

urlpatterns = [
    path("", views.TaskList.as_view(), name="task-list"),
    path("history/", views.History.as_view(), name="history"),
    path("tasks/new/", views.TaskCreate.as_view(), name="task-create"),
    path("tasks/<int:pk>/", views.TaskDetail.as_view(), name="task-detail"),
    path("tasks/<int:pk>/edit/", views.TaskUpdate.as_view(), name="task-update"),
    path("tasks/<int:pk>/delete/", views.TaskDelete.as_view(), name="task-delete"),
]

from locust import HttpUser,task,between
class Visitor(HttpUser):
    wait_time=between(.1,.3)
    @task
    def view(self):
        self.client.get('/',timeout=4)

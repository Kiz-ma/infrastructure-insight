# Thought process for this task


## Initial thoughts and planning

Given that in the Server Sorcery 101 task, we already set up the same required infrastructure for this task, I'll reuse the setup scripts from that and adjust as necessary.

For the app itself, I'll make a front end with React and a backend that can serve VM diagnostics, current CPU/RAM usage and other metrics. The backend will be made with Python FastAPI and containerized with Docker since Python has librariest that can easily serve VM diagnostics in JSON.

## Planned UFW Changes

Originally, the UFW rules were configured to deny all incoming connections by default, with only SSH on port 22 allowed. For this task, since the app will be running on non-standard ports (3000 for React and 8000 for FastAPI), I have to update the UFW rules to allow incoming traffic on these ports as well.

## Building the python backend
For the backend, I'm using FastAPI since it allows for a simple CRUD API setup, and to get system data I'll use psutil cause it has a lot of built in functions to get what I need.

Right now I've got a setup to return the hostname, os type, CPU usage percent, CPU count, memory info, uptime, and responding server ip. If anything else is missing then it would be easy to add as long as it's in psutil https://psutil.readthedocs.io/stable/#

Right now I've got this set up in the ./app/backend/main.py file.


## Backend dockerfile
For the dockerfile I'll have it pull a python slim image and install all the requirements, copy the app files into the image, and then set the entrypoint to expose port 8000 and run uvicorn which lets it listen for HTTP requests on port 8000.

## Nginx changes
I already have nginx set up to serve some static content in text files on app01, I'll make changes to have it serve the react front end and reroute any /api/ calls to the FastAPI backend I set up on app01. Also made ufw changes to allow port 8000 requests from web servers to the backend.

## Frontend setup
Before I try to even run vagrant, I'll set up a package.json to initialize a react app, an index.html to test it out, then an app.jsx and main.jsx to set up the dashboard with the API calling logic.
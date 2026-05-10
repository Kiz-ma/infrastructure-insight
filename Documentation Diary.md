# Thought process for this task


## Initial thoughts and planning

Given that in the Server Sorcery 101 task, we already set up the same required infrastructure for this task, I'll reuse the setup scripts from that and adjust as necessary.

For the app itself, I'll make a front end with React and a backend that can serve VM diagnostics, current CPU/RAM usage and other metrics. The backend will be made with Python FastAPI and containerized with Docker since Python has librariest that can easily serve VM diagnostics in JSON.

## Planned UFW Changes

Originally, the UFW rules were configured to deny all incoming connections by default, with only SSH on port 22 allowed. For this task, since the app will be running on non-standard ports (3000 for React and 8000 for FastAPI), I have to update the UFW rules to allow incoming traffic on these ports as well.

## Building the python backend
#!/usr/bin/env python3
import sys
import http.server
import socketserver

def run_server(port):
    # Custom handler to return a mock course page
    class CustomHandler(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200)
            self.send_header("Content-type", "text/html")
            self.end_headers()
            self.wfile.write(b"""
            <!DOCTYPE html>
            <html>
            <head>
                <title>Educative Courses</title>
                <style>
                    body { font-family: sans-serif; background: #f4f6f9; color: #333; padding: 20px; }
                    h1 { color: #0284c7; }
                    .course-card { background: white; padding: 15px; border-radius: 8px; margin-bottom: 10px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
                </style>
            </head>
            <body>
                <h1>Manage Infrastructure Using Terraform on GCP</h1>
                <p>Welcome to the containerized application deployed for this lab!</p>
                <div class="course-card">
                    <h3>Course List</h3>
                    <ul>
                        <li>Learn Terraform on Google Cloud</li>
                        <li>Docker and Kubernetes: The Complete Guide</li>
                        <li>Cloud Run Serverless Architecture</li>
                    </ul>
                </div>
            </body>
            </html>
            """)

    # Allow address reuse
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(("", port), CustomHandler) as httpd:
        print(f"Serving mock Django application on port {port}...")
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nStopping server.")

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "runserver":
        port = 8080
        if len(sys.argv) > 2:
            # parse port from 0.0.0.0:8080 or port number
            addr_port = sys.argv[2]
            if ":" in addr_port:
                port = int(addr_port.split(":")[1])
            else:
                port = int(addr_port)
        run_server(port)
    else:
        print("Usage: python3 manage.py runserver [addr:port]")

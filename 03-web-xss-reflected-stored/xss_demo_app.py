from flask import Flask, request, redirect, render_template_string

app = Flask(__name__)

comments = []

@app.route('/hello')
def hello():
    name = request.args.get('name', '')

    response = f"""
    <html>
        <head><title>Reflected XSS</title></head>
        <body>
            <h1> Baig Server says hello, {name}!</h1>
        </body>
    </html>
    """
    return response

@app.route('/view_comments', methods=['GET', 'POST'])
def view_comments():
    global comments

    if request.method == 'POST':
        comment = request.form.get('comment', '')
        comments.append(comment)
        return redirect('/view_comments')

    comments_html = "".join(f"<p>{comment}</p>" for comment in comments)
    response = f"""
    <html>
        <head><title>Stored XSS</title></head>
        <body>
            <h1>Comments Baig </h1>
            {comments_html}
            <form action="/view_comments" method="POST">
                <textarea name="comment"></textarea>
                <button type="submit">Submit Comment</button>
            </form>
        </body>
    </html>
    """
    return response

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8080, debug=True)
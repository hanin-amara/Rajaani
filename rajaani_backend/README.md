## 1. Setup

```bash
# from inside this rajaani_backend/ folder
python -m venv venv
source venv/bin/activate          # Windows: venv\Scripts\activate

pip install -r requirements.txt
```

## 2. Configure your database

You need a MySQL server running locally (MAMP/XAMPP/WAMP, or a plain
MySQL install all work). Create the database once:

```sql
CREATE DATABASE rajaani_db CHARACTER SET utf8mb4;
```

Copy `.env.example` to `.env` and fill in your real MySQL username/password,
then load it before running any Django command — easiest way for a school
project is `pip install python-dotenv` and add these two lines at the very
top of `manage.py`:

```python
from dotenv import load_dotenv
load_dotenv()
```

(Or just `export` the variables from `.env.example` manually in your terminal.)

## 3. Create tables and an admin user

```bash
python manage.py makemigrations accounts
python manage.py migrate
python manage.py createsuperuser
```

## 4. Run the server

```bash
python manage.py runserver 0.0.0.0:8000
```

- On the Android emulator, your Django server is reachable at `http://10.0.2.2:8000/`
  (not `localhost` — the emulator maps `10.0.2.2` to your computer).
- On a real phone, use your computer's local network IP, e.g. `http://192.168.1.23:8000/`.
- On iOS simulator, `http://127.0.0.1:8000/` works directly.


to run use :
python manage.py runserver 0.0.0.0:8000
et ipconfig :
pour changer ip4
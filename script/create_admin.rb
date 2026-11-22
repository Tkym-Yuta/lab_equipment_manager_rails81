require "io/console"

abort "この操作は対話端末から実行してください" unless $stdin.tty?
print "管理者名: "
name = $stdin.gets&.strip
print "メールアドレス: "
email = $stdin.gets&.strip
password = $stdin.getpass("初期パスワード（8文字以上）: ")
confirmation = $stdin.getpass("確認のためもう一度: ")
abort "パスワードが一致しません" unless password == confirmation
user = User.create!(name: name, email: email, password: password,
                    password_confirmation: confirmation, admin: true)
puts "管理者 #{user.email} を登録しました。パスワードは再表示されません。"

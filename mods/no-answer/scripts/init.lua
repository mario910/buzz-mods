-- Adapted from eftsev's No Answer = Wrong Answer.
Buzz.on('eliminator.no_answers', function(context)
    Buzz.log('timeout/lives/'..context.lives)
    return context.lives > 1
end)

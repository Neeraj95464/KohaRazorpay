package KohaRazorpay;

use Modern::Perl;
use CGI qw(:standard);
use C4::Context;
use C4::Auth;
use JSON;
use MIME::Base64;
use LWP::UserAgent;

sub show_payment_button {
    my ($borrower) = @_;

    return '' unless $borrower->{category_code} eq 'SR';

    return qq{
        <script src="https://checkout.razorpay.com/v1/checkout.js"></script>
        <button id="payButton">Pay ₹50 Monthly</button>
        <script>
        document.getElementById('payButton').onclick = function(e){
            var options = {
                "key": "YOUR_RAZORPAY_KEY",
                "amount": 5000,
                "currency": "INR",
                "name": "The Hyderabad Library",
                "description": "Monthly SR Fee",
                "handler": function (response){
                    fetch('/plugins/Razorpay/payment_callback', {
                        method: 'POST',
                        headers: { 'Content-Type': 'application/json' },
                        body: JSON.stringify({ razorpay_payment_id: response.razorpay_payment_id })
                    }).then(()=>alert('Payment Successful!'));
                },
                "prefill": { "name": "{$borrower->{firstname}} {$borrower->{surname}}", "email": "{$borrower->{email}}" }
            };
            var rzp = new Razorpay(options);
            rzp.open();
            e.preventDefault();
        }
        </script>
    };
}

sub payment_callback {
    my ($self, $c) = @_;
    my $data = $c->req->json;
    my $payment_id = $data->{razorpay_payment_id};

    my $ua = LWP::UserAgent->new;
    my $req = HTTP::Request->new(GET => "https://api.razorpay.com/v1/payments/$payment_id");
    $req->authorization_basic('YOUR_RAZORPAY_KEY', 'YOUR_RAZORPAY_SECRET');
    my $res = $ua->request($req);

    if($res->is_success){
        my $payment = decode_json($res->decoded_content);
        if($payment->{status} eq 'captured'){
            my $borrowernumber = get_borrower_from_session();
            my $dbh = C4::Context->dbh;
            my $sth = $dbh->prepare("INSERT INTO accountlines (borrowernumber, amount, comment, transdate, staffuser) VALUES (?, ?, ?, NOW(), ?)");
            $sth->execute($borrowernumber, 50, 'Monthly SR Fee via Razorpay', 'system');
        }
    }

    $c->render(json => { success => 1 });
}

1;

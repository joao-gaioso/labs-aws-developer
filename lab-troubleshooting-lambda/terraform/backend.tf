terraform {
  backend "s3" {
    # Preencha com o nome do seu bucket de estado
    # Crie o bucket antes de rodar terraform init:
    #   aws s3 mb s3://SEU-BUCKET-TFSTATE --region us-east-1
    bucket         = "SUBSTITUA-PELO-SEU-BUCKET-TFSTATE"
    key            = "lab-troubleshooting-lambda/terraform.tfstate"
    region         = "us-east-1"
  }
}